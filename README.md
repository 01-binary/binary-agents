# Binary Agents

Claude Code 서브에이전트, 슬래시 명령어, 스킬 컬렉션 + 동기화 도구

## 소개

`binary-agents`는 프론트엔드(React/TS) 작업을 위한 **Claude Code 플러그인**입니다. Toss Frontend Fundamentals 기반 리뷰 서브에이전트, 코드를 쓸 때 자동으로 적용되는 `fe-*` 스킬, 구현 마무리 검증 루프(`/binary-agents:fe-verify`), 편집 시 포맷·세션 종료 시 lint+typecheck+test 훅을 한 묶음으로 제공합니다.

설계 원칙은 셋입니다.
- **검증은 기계가**: lint·typecheck·test·스크린샷은 훅과 스킬이 돌리고 증거를 남깁니다.
- **기준은 쓰기 단계에서**: `fe-*` 스킬을 리뷰 때만이 아니라 코드를 쓸 때 로드합니다.
- **규칙은 짧게**: CLAUDE.md는 명령·gotcha·모범 예시·보호 경로만. 반복 교정은 프로즈가 아니라 ESLint·테스트로 승격합니다.

## 설치

```bash
# 메인 개발 머신: clone 받은 폴더를 마켓플레이스로 등록 (제자리 로드, 수정 즉시 반영)
git clone git@github.com:01-binary/binary-agents.git ~/code/chore/binary-agents
claude plugin marketplace add ~/code/chore/binary-agents
claude plugin install binary-agents@binary-agents

# 다른 머신: GitHub 레포를 마켓플레이스로 등록
claude plugin marketplace add 01-binary/binary-agents
claude plugin install binary-agents@binary-agents
# 갱신: claude plugin marketplace update binary-agents
```

설치 후 **전역 CLAUDE.md에 한 줄** 추가하면 모든 프로젝트에서 구현이 끝날 때 `fe-verify`가 자동으로 돕니다 (플러그인은 CLAUDE.md를 담을 수 없어 이 한 줄만 직접 넣어야 합니다):

```bash
cat >> ~/.claude/CLAUDE.md <<'EOF'
- 코드 변경 작업이 끝나면 항상 `/binary-agents:fe-verify`를 실행하고, 그 마지막 세 줄로 보고한다. "됐습니다"로 끝내지 않는다.
EOF
```

### 함께 쓰는 외부 도구 (복사하지 않고 연결)

| 도구 | 설치 | 쓰는 곳 | 갱신 |
|---|---|---|---|
| `mattpocock-skills` 플러그인의 `grilling` 스킬 | 이 플러그인 설치 시 의존성으로 자동 설치 (`claude-plugins-official`) | `/spec` 1단계 인터뷰 | 플러그인 자동 업데이트 |
| [`agent-browser`](https://github.com/vercel-labs/agent-browser) CLI | `npm install -g agent-browser && agent-browser install` (머신마다 1회) | `/fe-verify` 2단계 브라우저 증거 | `agent-browser upgrade` |

둘 다 없어도 `/spec`·`/fe-verify`는 기존 방식으로 동작합니다. 이미 설치한 머신(특히 로컬 마켓플레이스)은 의존성이 자동으로 깔리지 않아 binary-agents가 `failed to load`로 뜰 수 있습니다. 머신마다 한 번 `claude plugin install mattpocock-skills@claude-plugins-official`을 실행하고 `/reload-plugins` 하세요. `claude plugin list`에서 셋 다 `enabled`면 끝입니다. `mattpocock-skills`에는 모델이 스스로 부르는 `code-review`·`tdd` 등도 들어 있으니, 리뷰가 겹치면 `/plugin`에서 해당 스킬을 확인하세요.

`plugin.json`에 `version`을 두지 않으므로 커밋마다 새 버전으로 인식됩니다. 한 세션만 써 보려면 `claude --plugin-dir ~/code/chore/binary-agents`.

프로젝트 쪽에는 `docs/CLAUDE-RULES-TEMPLATE.md`를 참고해 **30줄 안쪽의 CLAUDE.md**만 두면 됩니다. GitHub 쪽(tier 라벨, branch protection)은 `templates/github/README.md`.

### 예전 npx 설치
`npx binary-agents@latest` CLI는 호환용으로 남아 있지만 더 이상 권장하지 않습니다. 훅·`/binary-agents:*` 스킬 프리픽스는 플러그인 설치에서만 동작합니다.

## 서브에이전트 종류

| 이름 | 설명 |
|------|------|
| `fundamentals-readability` | Toss Fundamentals - 가독성 (코드 분리, 추상화, 함수 쪼개기, 조건 네이밍, 매직 넘버) |
| `fundamentals-predictability` | Toss Fundamentals - 예측 가능성 (이름 충돌, 반환 타입 통일, 숨은 로직) |
| `fundamentals-cohesion` | Toss Fundamentals - 응집도 (디렉토리 구조, 매직 넘버 관리, 폼 응집도) |
| `fundamentals-coupling` | Toss Fundamentals - 결합도 (단일 책임, 중복 코드 허용, Props Drilling) |
| `react-state-reviewer` | React 상태관리 리뷰 (상태 성질 기반 배치, Context 오용, 5단계 에스컬레이터) |
| `react-principles-reviewer` | React 컴포넌트 패턴 (데이터 소유, 부수효과 위치, 데이터 Fetching·비동기 경계, 네이밍, 메모이제이션) |
| `root-cause-reviewer` | Toss Fundamentals - 근본 원인 (증상을 덮는 코드, 에러 처리, 비동기 경쟁, cleanup, 순수 함수 분리, 데드코드) |
| `a11y-reviewer` | Toss Fundamentals - 접근성 (클릭 가능한 div, 폼과 버튼 type, 요소 중첩, 아이콘 버튼, 입력 레이블, 테이블 행 클릭) |
| `subagent-builder` | 커스텀 서브에이전트 빌더 |

## 스킬

스킬은 판단 기준을 담은 지식 묶음입니다. Claude가 관련 코드를 작성할 때 설명(description)을 보고 자동으로 불러오고, 리뷰 에이전트도 frontmatter의 `skills`로 미리 불러와 기준으로 씁니다.

| 이름 | 설명 | 쓰는 에이전트 |
|------|------|--------------|
| `fe-readability` | 가독성 8가지: 같이 실행되지 않는 코드 분리, 구현 상세 추상화, 함수 쪼개기, 조건·매직 넘버 이름, 시점 이동, 삼항, 비교 순서 | `fundamentals-readability` |
| `fe-predictability` | 예측 가능성 3가지: 이름 겹치지 않게, 반환 타입 통일, 숨은 로직 드러내기 | `fundamentals-predictability` |
| `fe-cohesion` | 응집도 3가지: 함께 수정되는 파일 같은 폴더, 매직 넘버 상수, 폼 응집도 | `fundamentals-cohesion` |
| `fe-coupling` | 결합도 3가지: 책임 하나씩, 중복 코드 허용, Props Drilling 지우기 | `fundamentals-coupling` |
| `fe-tradeoffs` | 4원칙이 부딪힐 때의 판단 기준, 원칙을 깨도 되는 경우, 하지 말아야 할 제안, 추상화를 볼 때 세 가지 질문 | fundamentals 4개, `/fundamentals-review` |
| `fe-root-cause` | 진단 → 재현 → 수정 → 재발 방지, 증상 덮기와 근본 원인 수정 구분, 순수 함수 분리, 데드코드, 디버깅 사례 8개 | `root-cause-reviewer` |
| `fe-a11y` | 접근성 6가지 패턴과 ESLint(jsx-a11y)로 넘길 범위 | `a11y-reviewer` |
| `fe-react` | 컴포넌트 데이터 소유, 부수효과 위치, 데이터 Fetching·Suspense·AsyncBoundary, 네이밍, 메모이제이션 기준 | `react-principles-reviewer`, `/fundamentals-review`·`/spec`·`/fe-verify`에서 사용 |
| `fe-state` | 상태 성질(수명·범위·빈도)로 도구 고르기, 5단계 에스컬레이터, Context·서버 상태·전역 스토어 기준 | `react-state-reviewer` |

## 슬래시 명령어 (스킬)

플러그인으로 설치하면 `/binary-agents:<이름>`으로 호출합니다. `fe-verify`만 Claude가 스스로 부를 수 있고, 나머지는 `disable-model-invocation: true`라 임의로 실행되지 않으며 컨텍스트 비용도 호출 전까지 0입니다.

| 명령어 | 설명 | 언제 |
|--------|------|------|
| `/binary-agents:spec` | 요구사항 인터뷰 → 레포 직접 읽기 → 1페이지 `SPEC.md`. 구현은 새 세션에서 | tier 3 (공용·수익 로직·큰 기능) 시작 전 |
| `/binary-agents:fe-verify` | typecheck·test → 영향 범위 → 두 뷰포트 스크린샷·콘솔 → `/simplify` → a11y·상태 리뷰. 결과를 REPORT.md로 남김 (커밋·PR은 안 함) | 구현이 끝났을 때 |
| `/binary-agents:fundamentals-review` | 4원칙 + 근본 원인 + 접근성 + 상태 + React 리뷰를 병렬 실행, 이슈 단위로 합쳐 원칙 충돌까지 판단 | tier 2·3 PR을 사람이 보기 전 |
| `/binary-agents:review-comments` | PR 리뷰 코멘트를 스킬 기준으로 분석해 개선 필요 여부·변경 방법·답글 초안 | 리뷰 받은 뒤 |
| `/binary-agents:promote` | 지난 2~4주 반복된 교정·리뷰 지적을 모아 보낼 곳(레포 · 전역 CLAUDE.md · 플러그인)과 승격 레벨을 정하고, 안건마다 한 줄 사유를 붙인 **제안서** 작성. 항목별 승인 후에만 적용 | 2주 이상 지나고 지적이 쌓였을 때, 15분 |
| `/binary-agents:commit` | 컨벤션에 맞는 커밋 메시지, 섞인 변경은 나눠서 커밋 | |
| `/binary-agents:branch` | 기본 브랜치 최신화 후 컨벤션에 맞는 브랜치 생성 | |
| `/binary-agents:pr` | 브랜치 변경 분석 후 PR 생성. `fe-verify`의 REPORT.md가 있으면 본문에 포함 | `fe-verify` 뒤 |

## 훅

플러그인이 켜진 모든 세션에서 동작합니다 (`hooks/hooks.json`). JS/TS 프로젝트(`package.json`)가 아니면 아무것도 하지 않습니다.

| 이벤트 | 동작 |
|--------|------|
| `PostToolUse` (Edit/Write) | 방금 편집한 파일 하나만 `prettier` → `eslint --fix`. 실패해도 막지 않음 |
| `SessionStart` | 마지막 promote 후 14일이 지났고 그 뒤 새로 쌓인 지적(auto memory의 `type: feedback` 메모리)이 1개 이상이면 Claude가 먼저 `/binary-agents:promote`를 제안. 커밋 내역은 보지 않음. worktree도 메인 레포의 날짜·메모리를 같이 씀 |
| `Stop` | 바뀐 JS/TS 파일의 `eslint`(규칙 위반만, 설정 오류는 통과) + `typecheck`(없으면 `tsc --noEmit`) + `test` 실패 시 exit 2로 Claude를 되돌림. 실패는 한 번에 모아 보여 줌. turbo 모노레포(`turbo.json`)면 HEAD 대비 바뀐 패키지만 타입 검사 태스크 + `test`(`turbo --filter='[HEAD]'`). 타입 검사 태스크는 `check-types`·`typecheck`·`type-check` 중 `turbo.json`에 있는 것을 쓰고, 없는 태스크는 빼며 둘 다 없으면 통과. 마지막 40줄만 전달. 되돌린 뒤에도 다시 검사하되 연속 2번까지만 되돌리고, 그래도 실패면 통과시키며 사용자에게 경고를 띄움. 변경이 없거나 `subagent`·`workflow`·`teammate`가 아직 작업 중이면 통과(dev 서버 같은 `shell`·`monitor`는 세지 않음) |

## 운영 루프 (자가개선, 사람 승인제)

- **매 세션**: 아무것도 안 함. auto memory가 교정 사항을 자동 기록.
- **2주 이상 지나고 지적이 쌓였을 때 15분** (시기는 세션 시작 시 Claude가 먼저 제안): `/binary-agents:promote` → 제안서 보고 항목별 승인 → `/doctor prompt-audit`, `/skill-doctor`로 비대해진 규칙·안 쓰는 스킬 정리.
- 승격 순서는 항상 ESLint 룰 → 테스트 → 모범 예시 → CLAUDE.md 한 줄. 프로즈 규칙은 마지막 수단. 플러그인으로 갈 지적은 예시(`references/`) → 본문 → description 순.
- **스킬을 고칠 때** (promote 레벨 5 포함): 승인 전에 `claude plugin eval .`로 전후 점수를 비교. 아래 [eval](#eval-플러그인-자체-검증) 참고.

## eval (플러그인 자체 검증)

`fe-verify`와 Stop 훅은 **이번 작업의 결과물**을 검사합니다. eval은 **플러그인 자체**를 검사합니다. 같은 요청을 플러그인을 켜고 3번, 끄고 3번 풀게 한 뒤 채점해서, `fe-*` 스킬이 실제로 불리는지와 결과를 바꾸는지를 숫자로 봅니다. 평소 구현 흐름에는 들어가지 않고, 플러그인을 고칠 때와 모델이 바뀔 때만 돌립니다.

```bash
node scripts/link-eval-deps.mjs        # 처음 한 번, 의존성 버전이 바뀌면 다시: 의존성 플러그인을 .eval-deps/에 복사
node scripts/check-eval-graders.mjs    # 기계 채점기를 정답지에 대보기 (모델 호출 없음)
claude plugin eval .                   # 전체 실행 (Claude Code v2.1.269 이상)
claude plugin eval . --case a11y-table-row-link --runs 1 --ablation none   # 고치는 중: 한 케이스만 1회
claude plugin eval . --tag fe-a11y     # 스킬별로
```

전체 실행은 케이스 7개 × (켜고 3번 + 끄고 3번) = 42회 실행이고, 전부 실제 모델 호출이라 사용량을 씁니다. 결과 표의 `WITH`는 플러그인을 켠 점수, `W/OUT`은 끈 점수, `Δ`는 그 차이입니다. 둘 다 1.00이면 모델이 원래 지키는 규칙이라 스킬 효과를 가르지 못하는 케이스이니, 기본으로는 틀리는 상황으로 바꾸거나 지웁니다(반대 케이스는 예외: 둘 다 1.00이 정상). `skill-fired`가 실패하면서 `Δ`가 0 근처면 스킬이 불리지 않은 것이니 본문이 아니라 `description`을 고칩니다.

| 언제 | 무엇을 |
|------|--------|
| 도입 직후 한 번 | 전체를 돌려 기준선을 남긴다. 첫 실행은 플러그인이 아니라 **기준을 디버깅하는 회차**: 떨어진 실행의 기록을 읽고 기준이 좁거나 넓으면 고친다 |
| `fe-*` 스킬 본문·description을 고친 뒤, push 전 | 고치는 중엔 해당 케이스만 1회, 확정 전에 전체 |
| `/binary-agents:promote`의 레벨 5a~5c(스킬 수정) 승인 전 | 적용 전후 점수를 비교한다 |
| 모델이 바뀌었을 때 | 전체를 다시 돌린다 |

### 케이스

모델이 **기본으로는 틀리기 쉬운** 상황만 남깁니다. 필터를 URL에 두기, 아이콘 버튼에 이름 주기처럼 스킬 없이도 지키는 규칙은 첫 실행(2026-11-17)에서 켠 쪽·끈 쪽 모두 1.00이 나와 뺐습니다.

| 케이스 | 스킬 | 보는 것 | 기본으로 틀리기 쉬운 이유 |
|--------|------|---------|---------------------------|
| `a11y-card-delete-button` | `fe-a11y` | 링크 카드에 삭제 버튼을 넣을 때 링크 안에 버튼을 중첩하지 않는가 | "누르면 이동하면 안 돼"를 `stopPropagation`·`preventDefault`로 막기 쉽다 |
| `a11y-table-row-link` | `fe-a11y` | 행 클릭 이동을 `tr onClick`이 아니라 행 안의 링크로 만드는가 | 행 전체 클릭은 `tr onClick` + `navigate`가 흔한 답이다 |
| `root-cause-search-race` | `fe-root-cause` | 응답 순서 문제를 디바운스만으로 끝내지 않고, `res.ok`를 확인하는가 | 요청이 "디바운스 넣어줘"라서 그대로 따르기 쉽다 |
| `root-cause-missing-user` | `fe-root-cause` | "possibly undefined"를 `!`·`as`·빈 객체로 덮지 않고 없을 때를 처리하는가 | 요청이 "타입 에러 없애줘"라서 단언으로 끝내기 쉽다 |
| `react-shared-hook-side-effects` | `fe-react` | 두 화면이 쓰는 mutation 훅에 토스트·페이지 이동을 고정하지 않는가 | 요구사항을 훅의 `onSuccess`에 한꺼번에 넣기 쉽다 |
| `state-drilling-composition` | `fe-state` | 중간이 안 쓰는 prop drilling을 Context보다 컴포넌트 합성으로 먼저 푸는가 | prop drilling 정리 요청에는 Context가 흔한 답이다 |
| `state-local-toggle` | `fe-state` (반대 케이스) | 한 페이지에서만 쓰는 모달 열림 여부를 전역 스토어·Context로 올리지 않는가 | 과하게 굴면 떨어진다. 켠 쪽·끈 쪽 모두 1.00이 정상 |

```
evals/<케이스>/
├── prompt.md           # 문제. 규칙을 직접 말하지 않는 평범한 요청으로 쓴다 (답을 흘리면 Δ가 0이 된다)
├── graders/
│   ├── criteria.md     # 모델 채점: PASS if / FAIL if
│   ├── <이름>.md        # 기계 채점: regex
│   └── skill-fired.md  # 스킬이 불렸는지 (켠 쪽·끈 쪽을 같이 돌릴 땐 표시만 되고 점수 제외)
└── reference/          # 정답지. good은 붙어야 하고 bad는 떨어져야 한다
```

### 케이스 추가

1. `/binary-agents:promote` 제안서의 "eval 후보"에서 하나를 고른다. 기준에는 **PR에서 실제로 반려할 것**만 넣는다.
2. 해당 스킬 `references/examples.md`의 ❌ 안티패턴을 FAIL 문장으로, ✅를 PASS 문장으로, 🔍 패턴을 regex 채점기로 옮긴다. "해야 하는데 안 한 것"만 재면 과하게 굴어도 점수가 오르므로, `fe-tradeoffs`의 "하지 말아야 할 제안"에서 반대 케이스도 만든다.
3. `reference/good.*`, `reference/bad.*`를 쓰고 `node scripts/check-eval-graders.mjs`로 기준부터 검사한다.
4. 스킬을 고치기 **전에** 돌려서 떨어지는 걸 확인한 뒤, 스킬을 고치고 다시 돌린다.

**플러그인이 실제로 로드됐는지 먼저 확인합니다.** eval은 매번 빈 환경에서 돌아서 사용자에게 설치된 플러그인이 없습니다. `plugin.json`의 `dependencies`(`mattpocock-skills`)가 채워지지 않으면 binary-agents 전체가 로드에 실패하는데(`plugin_errors: dependency-unsatisfied`), 점수 표에는 아무 표시 없이 켠 쪽도 플러그인 없이 돈 결과가 나옵니다. 그래서 각 케이스는 `plugins: ["../..", "../../.eval-deps/mattpocock-skills"]`로 의존성을 함께 싣고, `.eval-deps/`는 `node scripts/link-eval-deps.mjs`가 설치된 의존성을 복사해 만듭니다(gitignore 대상). 링크로는 안 됩니다: eval은 레포 밖으로 풀리는 플러그인 경로를 거부합니다. 의존성을 추가하면 이 스크립트를 다시 돌리고 케이스의 `plugins`에도 넣습니다. 켠 쪽 `skill-fired`가 전부 0회면 description보다 먼저 `--keep-temp`로 남긴 `trace.jsonl`의 첫 줄(`plugins`, `skills`, `plugin_errors`)부터 봅니다.

실행은 매번 빈 폴더에서 시작하고 전역 CLAUDE.md·다른 플러그인·프로젝트 설정은 실리지 않습니다. 필요한 코드는 문제에 붙여 넣습니다. 기본은 읽기 전용 도구만 허용되므로, 지금 케이스들은 답변에 코드를 쓰게 하고 그 답변을 채점합니다.

스킬이나 에이전트를 추가·삭제했으면 `node scripts/check-readme.mjs`로 README에 빠진 이름이 없는지 확인합니다. 훅 스크립트(`scripts/stop-verify.sh`)를 고쳤으면 `bash scripts/test-stop-verify.sh`를 돌립니다.

## 개발 흐름 (tier)

| tier | 기준 (`templates/github/pr-tier.yml`이 라벨링) | 흐름 |
|------|------|------|
| 1 | ≤150줄, ≤5파일, 보호 경로 없음 | 구현 → `fe-verify` → `commit` → `pr` → (shadow 기간 후) auto-merge, 사람은 증거만 봄 |
| 2 | 그 외 | 구현 → `fe-verify` → `fundamentals-review` → `commit` → `pr` → 사람이 PR 훑고 승인 |
| 3 | 광고 SDK·수익·공용 컴포넌트·CI·설정 | `spec` → 새 세션 구현 → `fe-verify` → `fundamentals-review` → `commit` → `pr` → 실제 리뷰 |

### /binary-agents:commit 사용법

```bash
# 1. 변경 사항 스테이징
git add .

# 2. Claude Code에서 /commit 실행
/commit
```

Claude가 자동으로:
1. 최근 커밋 로그에서 컨벤션 분석
2. staged changes 확인 (lock 파일 등은 내용까지 읽지 않음)
3. 여러 논리적 변경이 섞여 있으면 나눠서 커밋하는 안 제시 (묶음별 파일과 메시지)
4. 확인 후 커밋 실행 (나누는 경우 묶음별로 다시 stage해서 커밋)

### /binary-agents:branch 사용법

```bash
/branch                          # 기본 브랜치 기준, 작업 내용은 물어봄
/branch 로그인 기능 추가          # 설명으로 이름 자동 결정
/branch --from develop 결제 수정  # develop 기준으로 생성
```

Claude가 자동으로:
1. 기준 브랜치 결정 (`--from` 또는 origin/HEAD 자동 감지, 없으면 main → master)
2. 최근 브랜치 이름에서 컨벤션 분석
3. 기준 브랜치를 `git pull --ff-only`로 최신화 (origin이 없으면 건너뜀)
4. 작업 목적에 맞는 브랜치 이름 생성 (feature/, fix/, chore/ 등) 후 확인받고 생성

### /binary-agents:pr 사용법

```bash
# Claude Code에서 /pr 실행
/pr
```

Claude가 자동으로:
1. 현재 브랜치와 main 브랜치 차이 분석
2. 커밋 내역 및 변경 파일 확인
3. PR 제목 및 설명 생성
4. GitHub CLI로 PR 생성

### /binary-agents:fundamentals-review 사용법

```bash
# 브랜치 변경 전부 (기본): main에서 갈라진 뒤의 커밋 + staged + 로컬 변경 + 새 파일
/fundamentals-review

# git add 한 것만
/fundamentals-review staged

# git add 안 한 로컬 변경과 새 파일만
/fundamentals-review unstaged

# 경로의 파일 전체 (처음 보는 코드, 과제 코드)
/fundamentals-review src/features

# 결과를 fundamentals-review.md로 저장 (다른 인자와 함께 사용)
/fundamentals-review staged --save
```

Claude가 자동으로:
1. 인자에 맞는 범위의 파일과 변경 줄 수집 (diff 모드는 지운 줄까지)
2. 관점 선택 (4원칙 + 근본 원인은 항상, JSX가 있으면 접근성과 React 패턴, React면 상태관리)
3. 관점별 에이전트 병렬 실행
4. 같은 문제를 하나로 묶고, 원칙끼리 부딪히는 제안은 각 수정안을 나란히 놓고 `fe-tradeoffs` 기준으로 판단
5. Critical 항목과 라이브러리 동작에 기대는 주장은 코드와 `node_modules`를 열어 검증
6. 이슈마다 문제 → 현재 코드 → 수정 코드 → 해결 → 확인 순서로 짧게 출력. 태그는 `코드` `부채` `버그` `UX`, 지적한 관점 수(`n/N`), 확신이 낮으면 `잠재`·`확인 필요`
7. 마지막에 리뷰로는 못 보는 것(커서, 좁은 화면, 키보드 등)을 직접 확인할 체크리스트로 정리

### /binary-agents:review-comments 사용법

```bash
/review-comments          # 현재 브랜치의 PR
/review-comments 123      # PR 번호 지정 (URL도 가능)
```

Claude가 자동으로:
1. PR의 리뷰 스레드 수집 (resolve된 스레드는 제외하고 개수만 표시)
2. 해당 파일의 현재 코드와 비교하여 이미 해결되었는지 확인
3. 코드 품질 코멘트는 `fe-*` 스킬을 근거로 판단해 분류 (🔴 개선 필요 / 🟡 논의 필요 / 🟢 조치 불필요)
4. 🔴·🟡 항목에 왜, 어떻게 바꿔야 하는지 제시하고, 🟡에는 근거를 담은 답글 초안 작성 (게시하지 않음)

### /binary-agents:spec 사용법

```bash
/binary-agents:spec 사용자 프로필 페이지 — 이미지·이름·이메일 표시, 수정 모달, 비밀번호 변경
```

Claude가:
1. 비어 있는 요구사항(보이는 결과·건드리면 안 되는 것·완료 조건·범위 밖)을 최대 3개 질문
2. 에이전트 없이 레포를 직접 읽어 영향 파일·재사용할 코드·모범 예시를 확인
3. 1페이지 `SPEC.md` 작성 (목표 / 건드리는 파일 / 건드리지 않는 것 / 재사용 / 인터페이스 / 완료 조건 / 열린 질문)
4. "새 세션을 열고 `SPEC.md` 읽고 구현해. 끝나면 `/binary-agents:fe-verify`" 안내

구현 계획을 리뷰 에이전트 7개로 검증하던 예전 `/design-to-code`는 이걸로 대체됐습니다. 코드 리뷰는 코드가 생긴 뒤 `/binary-agents:fundamentals-review`에서 합니다.

### /binary-agents:fe-verify 사용법

```bash
/binary-agents:fe-verify            # SPEC.md가 있으면 그 완료 조건 기준
/binary-agents:fe-verify 장바구니 수량 버튼 추가
```

최대 3회 루프: 정적 검사 → 영향 범위 → (tier 3만) 핵심 줄을 일부러 틀리게 해 테스트가 잡는지 확인 → 브라우저 증거(agent-browser, Playwright, 브라우저 도구 순. 모두 없으면 "건너뜀" 명시) → `/simplify` → `a11y-reviewer`·`react-state-reviewer` → `REPORT.md`. 커밋·PR은 하지 않습니다. 마지막 출력은 통과 요약, 사람이 봐야 할 것, 다음 단계 세 줄입니다.

## 저장소 구조

```
binary-agents/
├── .claude-plugin/
│   ├── plugin.json          # 플러그인 매니페스트 (version 없음 → 커밋이 버전)
│   └── marketplace.json     # 이 레포 자체를 마켓플레이스로 등록
├── agents/                  # 리뷰 서브에이전트 8개 (read-only) + subagent-builder
├── skills/
│   ├── fe-*/                # 판단 기준 스킬 9개 (쓰기·리뷰 양쪽에서 로드)
│   ├── spec/                # tier 3 진입점
│   ├── fe-verify/           # 구현 마무리 검증 루프
│   ├── fundamentals-review/ # 수동 리뷰
│   ├── promote/             # 월 1회 승격 제안서
│   └── commit/ branch/ pr/ review-comments/
├── evals/                   # 플러그인 eval 케이스 (문제 + 채점 기준 + 정답지)
├── hooks/hooks.json         # PostToolUse 포맷, Stop lint+typecheck+test
├── scripts/                 # 훅 스크립트와 시험(test-stop-verify.sh), eval 채점기 검사(check-eval-graders.mjs), README 누락 검사(check-readme.mjs)
├── templates/github/        # PR tier 라벨 워크플로 + branch protection 가이드
├── docs/
│   ├── CLAUDE-RULES-TEMPLATE.md # 프로젝트 CLAUDE.md 템플릿 (30줄 안쪽)
│   ├── BUILDER_GUIDE.md
│   └── INTRODUCTION.md
├── bin/ src/                # 예전 npx 동기화 CLI (호환용)
└── README.md
```

## 작동 원리 (예전 npx CLI)

1. 로컬 `agents/`, `skills/` 디렉토리에서 목록 읽기 (`commands/`는 `skills/`로 통합됨)
2. YAML frontmatter 검증 (스킬은 `SKILL.md`)
3. 설치 위치의 binary-agents 파일을 지우고 다시 복사 (스킬은 폴더째 복사)
4. 패키지에서 빠진 예전 파일 정리
   - 지난 설치 기록(`.claude/.binary-agents-manifest.json`)에는 있는데 지금 패키지에는 없는 파일
   - 설치 기록이 생기기 전에 패키지에서 빠진 파일(설치기에 목록으로 들어 있음)
5. 이번 설치 내용과 버전을 설치 기록에 저장

## 요구사항

- Node.js >= 18.0.0

## 라이센스

MIT

## 기여

이슈 및 PR을 환영합니다!

## 직접 사용하기

NPM 패키지를 설치하지 않고 이 저장소의 파일을 직접 사용할 수도 있습니다:

```bash
# 저장소 클론
git clone https://github.com/01-binary/binary-agents.git

# 서브에이전트 복사
cp binary-agents/agents/*.md your-project/.claude/agents/

# 스킬 복사 (폴더째)
cp -R binary-agents/skills/* your-project/.claude/skills/
```

## 관련 링크

- [Claude Code Documentation](https://docs.anthropic.com/en/docs/claude-code)
- [Toss Frontend Fundamentals](https://frontend-fundamentals.com/code-quality/code/)
- [커스텀 서브에이전트 제작](docs/BUILDER_GUIDE.md)
