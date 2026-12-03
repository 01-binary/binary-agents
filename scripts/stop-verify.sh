#!/usr/bin/env bash
# Stop: 바뀐 파일의 lint, typecheck + test 가 깨져 있으면 exit 2 로 Claude를 되돌린다.
# - 되돌린 뒤(stop_hook_active=true)에도 다시 검사한다. 한 체인에서 최대 2번만 되돌리고, 그래도 실패면 통과시키되 사용자에게 경고(systemMessage)를 띄운다
# - subagent·workflow·teammate 가 아직 작업 중이면 통과. dev 서버 같은 shell·monitor 등 그 밖의 백그라운드 작업은 세지 않는다
# - JS/TS 프로젝트가 아니면 통과
# - 실패 로그는 마지막 40줄만 stderr 로
set -u
input="$(cat)"
active="$(printf '%s' "$input" | jq -r '.stop_hook_active // false')"
# 되돌림 횟수는 세션별 파일에 적는다. 이 훅 때문에 계속 중이 아니면 새 체인이므로 0부터 다시 센다
max_blocks=2
sid="$(printf '%s' "$input" | jq -r '.session_id // empty' | tr -cd 'A-Za-z0-9._-')"
count_file="${TMPDIR:-/tmp}/binary-agents-stop-verify-${sid:-nosession}"
[ "$active" = "true" ] || rm -f "$count_file" 2>/dev/null
# 이 작업 폴더를 아직 고치고 있을 수 있는 작업만 센다. dev 서버 같은 shell·monitor 등 그 밖의 타입은 게이트를 끄지 않는다
bg="$(printf '%s' "$input" | jq -r '[(.background_tasks // []) | arrays | .[] | objects | select(.type == "subagent" or .type == "workflow" or .type == "teammate")] | length')"
[ "$bg" != "0" ] && exit 0
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty')"
[ -n "$cwd" ] && cd "$cwd" || exit 0
[ -f package.json ] || exit 0

# 변경이 없으면 검사할 게 없다
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  [ -z "$(git status --porcelain 2>/dev/null)" ] && exit 0
fi

if   [ -f pnpm-lock.yaml ]; then run="pnpm"
elif [ -f yarn.lock ];      then run="yarn"
elif [ -f bun.lockb ] || [ -f bun.lock ]; then run="bun"
else run="npm run"; fi

has_script() { jq -e --arg s "$1" '.scripts[$s] // empty' package.json >/dev/null 2>&1; }

log="$(mktemp)"; fail=0; label="typecheck/test"

# --- lint: 바뀐 JS/TS 파일만 본다. 자동 수정은 PostToolUse 훅이 이미 했으니 여기선 남은 위반만 잡는다
# eslint 종료 코드 1 = 규칙 위반, 2 = 설정 없음·설정 오류. 2 는 Claude가 코드로 고칠 문제가 아니라 실패로 보지 않는다
lint_log="$(mktemp)"; lint_fail=0
changed_lint_files() {
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  { git diff --name-only --relative HEAD 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } |
    grep -E '\.(ts|tsx|js|jsx|mjs|cjs)$' | sort -u |
    while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done
}
# 파일에서 가장 가까운 package.json 폴더. 현재 폴더(.)까지만 올라간다 — 모노레포면 패키지별 eslint 설정을 따른다
pkg_dir_of() {
  d="$(dirname "$1")"
  while [ "$d" != "." ] && [ ! -f "$d/package.json" ]; do d="$(dirname "$d")"; done
  printf '%s\n' "$d"
}
# 패키지 폴더에서 현재 폴더까지 올라가며 eslint 를 찾는다 (호이스팅된 루트 node_modules 포함)
eslint_bin_for() {
  d="$1"
  while :; do
    if [ -x "$d/node_modules/.bin/eslint" ]; then
      printf '%s/eslint\n' "$(cd "$d/node_modules/.bin" && pwd)"; return 0
    fi
    [ "$d" = "." ] && return 1
    d="$(dirname "$d")"
  done
}
lint_files="$(changed_lint_files)"
if [ -n "$lint_files" ]; then
  tab="$(printf '\t')"
  pairs="$(printf '%s\n' "$lint_files" | while IFS= read -r f; do printf '%s\t%s\n' "$(pkg_dir_of "$f")" "$f"; done)"
  while IFS= read -r pkg; do
    bin="$(eslint_bin_for "$pkg")" || continue
    set --
    while IFS="$tab" read -r p f; do
      [ "$p" = "$pkg" ] || continue
      if [ "$pkg" = "." ]; then set -- "$@" "$f"; else set -- "$@" "${f#"$pkg"/}"; fi
    done <<<"$pairs"
    (cd "$pkg" && "$bin" "$@") >>"$lint_log" 2>&1
    [ $? -eq 1 ] && lint_fail=1
  done <<<"$(printf '%s\n' "$pairs" | cut -f1 | sort -u)"
fi

# turbo.json 에 정의된 태스크인지. 없는 태스크를 넘기면 turbo 가 "Could not find task" 로 실패해 검사 실패로 오인한다
# turbo.json 은 주석을 허용해 jq 로 못 읽을 수 있으므로 키 이름으로 찾는다
has_turbo_task() { grep -Eq "\"$1\"[[:space:]]*:" turbo.json; }

# turbo 모노레포면 HEAD 대비 바뀐 패키지(커밋 안 한 변경 포함)만 검사한다 — 전체 앱을 돌리면 느리고 상관없는 앱 실패에 걸린다
if [ -f turbo.json ]; then
  # 타입 검사 태스크 이름은 레포마다 다르다 (check-types, typecheck, type-check)
  turbo_tasks=""
  for t in check-types typecheck type-check; do
    if has_turbo_task "$t"; then turbo_tasks="$t"; break; fi
  done
  has_turbo_task test && turbo_tasks="${turbo_tasks:+$turbo_tasks }test"
  # 태스크가 없으면 typecheck·test 만 건너뛴다 (lint 결과는 그대로 본다)
  if [ -n "$turbo_tasks" ]; then
    label="바뀐 패키지의 ${turbo_tasks// //}"
    # shellcheck disable=SC2086 # 태스크 이름은 공백으로 나눠 넘긴다
    npx turbo run $turbo_tasks --filter='[HEAD]' >"$log" 2>&1 || fail=1
  fi
else
  if has_script typecheck; then
    $run typecheck >"$log" 2>&1 || fail=1
  elif [ -f tsconfig.json ] && [ -x node_modules/.bin/tsc ]; then
    node_modules/.bin/tsc --noEmit -p tsconfig.json >"$log" 2>&1 || fail=1
  fi

  if [ $fail -eq 0 ] && has_script test; then
    CI=1 $run test >"$log" 2>&1 || fail=1
  fi
fi

if [ $fail -eq 0 ] && [ $lint_fail -eq 0 ]; then
  rm -f "$log" "$lint_log" "$count_file"; exit 0
fi

# 실패한 검사 이름과, 실패 로그 끝 n줄. 둘 다 실패면 lint 에 3/8, 나머지에 5/8 을 나눠 준다
if [ $lint_fail -eq 1 ] && [ $fail -eq 1 ]; then label="lint(바뀐 파일)·${label}"
elif [ $lint_fail -eq 1 ]; then label="lint(바뀐 파일)"; fi
fail_tail() {
  if [ $lint_fail -eq 1 ] && [ $fail -eq 1 ]; then
    echo "--- lint"; tail -n $(($1 * 3 / 8)) "$lint_log"
    echo "--- ${label#*·}"; tail -n $(($1 - $1 * 3 / 8)) "$log"
  elif [ $lint_fail -eq 1 ]; then tail -n "$1" "$lint_log"
  else tail -n "$1" "$log"; fi
}
cleanup_logs() { rm -f "$log" "$lint_log"; }

# 더 붙잡지 않고 통과시키되, 아직 실패 중이라는 걸 사용자 화면에 띄운다 (exit 0 + stdout JSON 의 systemMessage)
warn_pass() {
  msg="[binary-agents stop-verify] ${label} 가 아직 실패 중입니다. 되돌려도 고쳐지지 않아 여기서 턴을 끝냅니다. 마지막 10줄:
$(fail_tail 10)"
  cleanup_logs
  jq -cn --arg m "$msg" '{systemMessage: $m}'
  exit 0
}

n=0
[ -f "$count_file" ] && n="$(cat "$count_file" 2>/dev/null)"
case "$n" in ''|*[!0-9]*) n=0 ;; esac
[ "$n" -ge "$max_blocks" ] && warn_pass
# 횟수를 적지 못하면 끝없이 되돌릴 수 있으니, 이미 되돌려진 상태에서는 경고만 하고 통과시킨다
if ! { printf '%s\n' "$((n + 1))" >"$count_file"; } 2>/dev/null; then
  [ "$active" = "true" ] && warn_pass
fi

{
  echo "[binary-agents stop-verify] ${label} 실패. 고치고 다시 끝내라 (되돌림 $((n + 1))/${max_blocks}). 마지막 40줄:"
  fail_tail 40
} >&2
cleanup_logs; exit 2
