#!/usr/bin/env bash
# stop-verify.sh 시뮬레이션 테스트: 가짜 Stop 훅 입력 + 가짜 프로젝트로 종료 코드와 메시지를 확인한다
# 실행: bash scripts/test-stop-verify.sh   (필요: bash 3.2+, git, jq, npm)
# eslint 는 진짜 대신 가짜 실행 파일을 쓴다 — 레포 밖 설치에 기대지 않고, 종료 코드 규약(1 = 위반, 2 = 설정 없음)만 흉내 낸다
set -u
HOOK="$(cd "$(dirname "$0")" && pwd)/stop-verify.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
pass=0; failed=0

# 가짜 프로젝트: git 레포 + package.json + 가짜 eslint. 첫 커밋 뒤에는 변경이 없는 상태
new_project() {
  P="$WORK/$1"; mkdir -p "$P/node_modules/.bin" "$P/.tmp"; cd "$P" || exit 1
  git init -q
  printf 'node_modules\n.tmp\n' >.gitignore
  echo '{ "name": "fake", "private": true }' >package.json
  echo 'export default [];' >eslint.config.mjs
  cat >node_modules/.bin/eslint <<'SH'
#!/usr/bin/env bash
[ -f eslint.config.mjs ] || { echo "ESLint couldn't find an eslint.config file" >&2; exit 2; }
rc=0
for f in "$@"; do grep -q LINT_ERROR "$f" && { echo "$f: LINT_ERROR no-unused-vars"; rc=1; }; done
exit $rc
SH
  chmod +x node_modules/.bin/eslint
  echo 'export const ok = 1;' >ok.js
  git add -A && git -c user.email=t@t -c user.name=t commit -qm base
}
failing_test() { jq '.scripts.test = "echo TESTFAIL; exit 1"' package.json >p.json && mv p.json package.json; }
passing_test() { jq '.scripts.test = "exit 0"' package.json >p.json && mv p.json package.json; }

# hook <세션> <stop_hook_active> [background_tasks JSON] → 종료 코드. stdout·stderr 는 .tmp/out·err
hook() {
  printf '{"session_id":"%s","cwd":"%s","stop_hook_active":%s,"background_tasks":%s}' "$1" "$PWD" "$2" "${3:-[]}" |
    TMPDIR="$PWD/.tmp" bash "$HOOK" >.tmp/out 2>.tmp/err
  echo $?
}
# expect <이름> <실제 종료 코드> <기대 종료 코드> [stderr·stdout 에 있어야 할 문자열]
expect() {
  ok=1
  [ "$2" = "$3" ] || ok=0
  if [ -n "${4:-}" ] && ! grep -qF -- "$4" .tmp/err .tmp/out; then ok=0; fi
  if [ $ok = 1 ]; then pass=$((pass + 1)); echo "ok   $1"
  else failed=$((failed + 1)); echo "FAIL $1 (exit $2, 기대 $3${4:+, 문자열 \"$4\"})"; sed 's/^/     /' .tmp/err .tmp/out; fi
}

# --- 기본 게이트
new_project base
expect "변경 없음 → 통과" "$(hook s0 false)" 0
failing_test
expect "백그라운드 없음 + test 실패 → 되돌림" "$(hook s1 false)" 2 "되돌림 1/2"
expect "shell 백그라운드(dev 서버)는 세지 않음 → 되돌림" "$(hook s2 false '[{"type":"shell"}]')" 2 "TESTFAIL"
expect "subagent 가 작업 중 → 통과" "$(hook s3 false '[{"type":"subagent"}]')" 0

# --- 되돌림 횟수
expect "체인 1번째 실패 → 되돌림 1/2" "$(hook chain false)" 2 "되돌림 1/2"
expect "체인 2번째 실패 → 되돌림 2/2" "$(hook chain true)" 2 "되돌림 2/2"
expect "체인 3번째 실패 → 경고하고 통과" "$(hook chain true)" 0 "systemMessage"
expect "새 체인 → 다시 1/2부터" "$(hook chain false)" 2 "되돌림 1/2"
passing_test
expect "재검사 통과 → 통과" "$(hook chain true)" 0
failing_test
expect "통과 뒤 같은 세션 실패 → 카운터가 리셋돼 1/2" "$(hook chain true)" 2 "되돌림 1/2"

# --- lint (바뀐 파일만)
new_project lint
echo 'const x = 1; // LINT_ERROR' >bad.js
expect "lint 위반만 → 되돌림" "$(hook l1 false)" 2 "lint(바뀐 파일) 실패"
echo 'export const x = 1;' >bad.js
expect "lint 위반 고친 뒤 → 통과" "$(hook l1 true)" 0
echo '// LINT_ERROR' >>ok.js
expect "커밋된 파일을 고쳐 생긴 위반도 잡음" "$(hook l2 false)" 2 "ok.js: LINT_ERROR"
git checkout -q ok.js
echo 'const x = 1; // LINT_ERROR' >bad.js
failing_test
expect "lint + test 둘 다 실패 → 한 번에 보고" "$(hook l3 false)" 2 "lint(바뀐 파일)·typecheck/test"
if grep -q -- '--- lint' .tmp/err && grep -q TESTFAIL .tmp/err; then pass=$((pass + 1)); echo "ok   두 실패 로그가 모두 stderr 에 있음"
else failed=$((failed + 1)); echo "FAIL 두 실패 로그가 모두 stderr 에 있음"; fi
passing_test
rm eslint.config.mjs
expect "eslint 설정 없음(exit 2) → 막지 않음" "$(hook l4 false)" 0

new_project mono
mkdir -p packages/app
echo '{ "name": "app", "private": true }' >packages/app/package.json
echo 'export default [];' >packages/app/eslint.config.mjs
rm eslint.config.mjs; git add -A; git -c user.email=t@t -c user.name=t commit -qm pkg
echo 'const x = 1; // LINT_ERROR' >packages/app/bad.js
expect "모노레포 패키지 위반(루트 eslint, 패키지 설정) → 되돌림" "$(hook m1 false)" 2 "bad.js: LINT_ERROR"
echo '{ "tasks": { "build": {} } }' >turbo.json
expect "turbo 태스크 없음이어도 lint 는 봄 → 되돌림" "$(hook m2 false)" 2 "lint(바뀐 파일)"

new_project space
mkdir -p "src/my dir"
echo 'const x = 1; // LINT_ERROR' >"src/my dir/a b.js"
expect "공백 든 경로 → 되돌림" "$(hook sp false)" 2 "a b.js: LINT_ERROR"

echo
echo "통과 $pass / 실패 $failed"
[ $failed -eq 0 ]
