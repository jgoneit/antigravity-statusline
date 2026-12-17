# 🏆 antigravity-statusline

> [Google Antigravity CLI (`agy`)](https://antigravity.google/docs/cli/statusline)용 4행 커스텀 상태줄입니다. 공식 Antigravity 로고 컬러 팔레트, Orchestrator 플래너→실행기 표시, 실시간 쿼터 게이지, 로컬 세션+서브에이전트 추정 비용 계산, 그리고 오른쪽 반블록 Antigravity 로고 트로피를 제공합니다.

[English](./README.md) | **한국어**

![antigravity-statusline 실시간 데모](./docs/demo.gif)

[claude-statusline](https://github.com/jgoneit/claude-statusline)과 [claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas)의 4행 구성을 `agy` CLI JSON 페이로드와 워크플로에 맞게 재설계했습니다.

- 🧭 **Orchestrator 대응 헤더**: 플래너→실행기 모델 조합과 추론 강도별 색상(`Orch Carbon high→Neon xhigh`), `cycle_mode`(`plan` / `auto` / `edits`), 샌드박스(`sbx`), Vim 모드(`N`/`I`/`V`/`VL`), 현재 폴더, 캐시된 git 상태(`+staged ~modified ↑ahead ↓behind`)를 한 줄에 표시
- 🌈 **Antigravity 그라데이션 게이지**: Electric Blue → Emerald → Sun Yellow → Coral Red 10칸 반블록(`▌`, 5% 해상도) 게이지로 `ctx`, `5h`, `7d`를 표시하며, 활성 모델에 따라 `gemini-*` / `3p-*` 쿼터 버킷을 자동 선택
- 💸 **세션 + 서브에이전트 누적 추정 비용(`~$X.XX`)**: `agy`가 공식 `.cost.total_usd`를 내려주면 그대로 쓰고, 미제공 시 `transcript.jsonl`과 재귀적으로 생성된 모든 서브에이전트 로그를 모델별 API 정가로 합산(`agy` v1.5.32의 `.gemini/antigravity` vs `.gemini/antigravity-cli` 경로 버그 자동 보정 + `stat -L` 지문 캐시 포함)
- 🏆 **15×4 반블록 Antigravity 로고 트로피**: 황금 단상(`· AGY ·`) 위에 올라간 그라데이션 아치와 2초 주기로 반짝이는 별빛(`✧` ↔ `✦`). 터미널 폭이 좁으면 깨지지 않도록 자동으로 생략
- 🎄 **크리스마스 겨울 테마 포함 (`xmas-statusline.sh`)**: `agy`용으로 포팅한 순수 ASCII 눈·눈사람·산타·썰매 애니메이션 스크립트도 함께 제공

## 🚀 빠른 시작

```bash
git clone https://github.com/jgoneit/antigravity-statusline.git
ln -s "$PWD/antigravity-statusline/antigravity-statusline.sh" ~/.gemini/antigravity-cli/antigravity-statusline.sh
```

그다음 `~/.gemini/antigravity-cli/settings.json`에 등록합니다.

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.gemini/antigravity-cli/antigravity-statusline.sh",
    "enabled": true
  }
}
```

`agy` 세션을 열거나 다음 상태가 갱신되면 프롬프트 박스 아래에 바로 표시됩니다.

## 📋 요구 사항

- 🐚 **bash**: macOS 기본 bash 3.2 이상에서 동작합니다
- 🔧 **[jq](https://jqlang.github.io/jq/)**: `brew install jq` / `sudo apt install jq`
- 🎨 **컬러 터미널**: truecolor(24-bit)를 자동 감지하며, 미지원 환경에서는 256색 팔레트로 자동 폴백합니다
- 🚀 **Google Antigravity CLI (`agy`)**: `stdin`으로 세션 JSON(`terminal_width`, `quota`, `context_window`, `transcript_path` 등)을 전달합니다

## ⚙️ 설정

| 변수 | 값 | 효과 |
|---|---|---|
| `STATUSLINE_COLOR` | `truecolor` \| `256` | 색 깊이 강제 지정(기본은 자동 감지) |
| `AGY_TROPHY` | `0` | 오른쪽 Antigravity 로고 트로피 숨김(4행 텍스트만 표시) |
| `AGY_TROPHY_STATIC` | `1` | 2초 주기 모서리 별빛 반짝임 비활성화 |
| `AGY_MARGIN` | 숫자(기본 `6`) | 오른쪽 끝에 비워 둘 여백 칸 수(줄바꿈 시 값을 키우세요) |
| `AGY_COST_PREFIX` | 문자열(기본 `~`) | 로컬 추정 비용 앞 접두사(`AGY_COST_PREFIX=""`로 `~` 숨김 가능) |
| `STATUSLINE_DEMO_PCT` | `0`–`100` | 스크린샷용: 모든 게이지를 해당 퍼센트로 채움 |
| `AGY_NOW` | epoch 초 | 테스트용: 특정 시각으로 실행 |
| `AGY_STATUSLINE_DUMP` | 파일 경로 | 디버그용: `stdin` 원본 JSON을 해당 파일에 저장 |

`~/.gemini/antigravity-cli/settings.json`의 `command` 앞에 붙여 지정할 수 있습니다.

```json
"command": "AGY_COST_PREFIX='' AGY_MARGIN=8 ~/.gemini/antigravity-cli/antigravity-statusline.sh"
```

## 👀 표시 내용

![antigravity-statusline 스크린샷](./docs/screenshot.png)

| 행 | 표시 내용 |
|---|---|
| `Orch Carbon high→Neon xhigh  auto sbx  antigravity-statusline  main +1 ~2` | 모델/Orchestrator 조합 + 추론 강도 색상, 모드·샌드박스·Vim 배지, 현재 폴더, git 브랜치 + `+staged ~modified ↑ahead ↓behind` |
| `ctx █████▌░░░░  58%  ·  ~$1.84  ·  ⧗ 00h 47m  ·  sub:1  ·  bg:1` | 컨텍스트 사용량 게이지, 세션+서브에이전트 추정 비용, 정확한 세션 경과 시간, 실행 중인 서브에이전트(`sub:N`), 백그라운드 작업(`bg:N`) |
| `5h  ██▌░░░░░░░  23%  ·  ⧗ 02h 39m` | 5시간 쿼터 버킷(`gemini-5h` 또는 `3p-5h`) 사용률과 리셋까지 남은 시간 |
| `7d  ███████▌░░  76%  ·  ⧗ Sun 10:06` | 주간 쿼터 버킷(`gemini-weekly` 또는 `3p-weekly`) 사용률과 로컬 리셋 시각 |

첫 응답 전에는 `5h`/`7d` 자리에 흐린 `--%` 플레이스홀더를 표시해 레이아웃이 흔들리지 않습니다.

## 🎄 보너스: 크리스마스 겨울 테마 (`xmas-statusline.sh`)

![antigravity-statusline 크리스마스 테마 스크린샷](./docs/xmas-screenshot.png)

[claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas)를 `agy`용으로 포팅한 `xmas-statusline.sh`도 함께 들어 있습니다. Orchestrator 표시, 쿼터 버킷 자동 선택, 로컬 누적 비용 추정을 동일하게 지원하면서 오른쪽에 쌓이는 눈·눈사람·산타·트리·썰매 장면을 그려 줍니다.

```bash
ln -s "$PWD/antigravity-statusline/xmas-statusline.sh" ~/.gemini/antigravity-cli/xmas-statusline.sh
```

`~/.gemini/antigravity-cli/settings.json`의 `"command"`를 `~/.gemini/antigravity-cli/xmas-statusline.sh`로 바꾸면 적용됩니다. 추가 환경 변수: `XMAS_SCENE=0`, `XMAS_MARGIN=N`, `XMAS_NOW=<epoch>`.

## 💸 로컬 추정 비용 동작 방식

개인 Google AI Pro / Ultra 구독 계정에서는 서버 측 비용 계산 플래그가 꺼져 있어 `agy`가 상태줄 JSON에서 `.cost` 객체를 생략합니다.

1. **공식 비용 우선**: `agy`가 양수 `.cost.total_usd`(또는 `.cost.total_cost_usd`)를 전달하면 그대로 표시합니다(`estimated: false`면 `$0.42`, `true`면 `~$0.42`).
2. **대화 로그 + 서브에이전트 트리 합산**: `.cost`가 없거나 `0`이면 `transcript.jsonl`과 `invoke_subagent`로 생성된 하위 서브에이전트 로그(최대 64개, UUID 경로 검증)를 재귀 탐색해 모든 `PLANNER_RESPONSE` 및 `CHECKPOINT` 스텝을 모델별 단가로 합산합니다(`agy` 로그에서 `input_tokens`는 캐시 제외 순수 입력, `output_tokens`는 thinking 포함 출력 토큰입니다).
3. **`agy` v1.5.32 `transcript_path` 버그 보정**: `agy`가 실제 로그 위치(`~/.gemini/antigravity-cli/brain/...`) 대신 `~/.gemini/antigravity/brain/...`(`-cli` 누락)을 넘기는 경우, 읽기 가능한 일반 파일(`[ -f ] && [ -r ]`)이 존재하는 `-cli` 경로로 자동 보정해 세션 시간(`⧗`)과 누적 비용을 모두 정확하게 계산합니다.
4. **지문 캐시 & 안전성**: `$TMPDIR`에 전체 transcript 트리의 존재 비트마스크 + `stat -L` 크기/mtime 지문을 원자적으로(`mktemp` + `mv`) 캐싱해 캐시 히트 시 ~25ms 수준으로 동작하며, `jq -Rrn` + `fromjson?`을 사용해 쓰기 도중 잘린 마지막 JSONL 줄이 있어도 깨지지 않습니다.
5. **단일 턴 폴백**: 아직 `transcript.jsonl`이 생성되지 않았으면 `context_window.current_usage`로 폴백합니다.

<details>
<summary>📊 로컬 추정에 사용하는 모델별 API 정가표 (1M 토큰당 USD)</summary>

| 모델 패밀리 | 비캐시 입력 | 캐시 읽기 | 출력 (thinking 포함) |
|---|---:|---:|---:|
| Gemini 4 Carbon / Gemini 4 Argon | $4.00 | $0.20 | $20.00 |
| Gemini 4 Neon | $3.00 | $0.15 | $15.00 |
| Gemini 4 Hydrogen | $1.50 | $0.075 | $7.50 |
| Claude Opus 5.5 | $4.00 | $0.20 | $20.00 |
| Claude Sonnet 5.5 | $2.00 | $0.10 | $10.00 |
| Claude 4 Opus / Sonnet / Haiku | $5.00 / $3.00 / $1.00 | $0.50 / $0.30 / $0.10 | $25.00 / $15.00 / $5.00 |
| Gemini 3.8 Flash | $0.75 *(2026)* / $1.50 *(2027+)* | $0.075 / $0.15 | $3.75 / $7.50 |
| Gemini 3.1 Pro (≤200k / >200k) | $2.00 / $4.00 | $0.20 / $0.40 | $12.00 / $18.00 |
| Gemini 2.5 Pro / Flash / Flash-Lite | $1.25 / $0.30 / $0.10 | $0.31 / $0.0375 / $0.01 | $10.00 / $2.50 / $0.40 |

</details>

## 🎬 데모 이미지 다시 만들기

GIF와 스크린샷은 목업이 아니라 두 스크립트의 실제 ANSI 출력을 직접 렌더링했습니다.

```bash
uv run --with pillow python docs/render_demo.py
```

임시 mock git 저장소와 `transcript.jsonl`을 만들어 두 스크립트를 실행한 뒤, 24-bit 전경/배경색과 반블록(`▀`/`▄`) 문자를 해석해 macOS 터미널 창 형태로 그립니다(Menlo + Apple Symbols 폰트 사용).

## ☀️ 함께 보기

- [claude-statusline](https://github.com/jgoneit/claude-statusline): Claude Code용 여름 노을 상태줄
- [claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas): Claude Code용 크리스마스 눈 내리는 상태줄

## 📄 라이선스

[MIT](./LICENSE)
