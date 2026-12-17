# 🏆 antigravity-statusline

> A 4-row status line for [Google Antigravity CLI (`agy`)](https://antigravity.google/docs/cli/statusline) — official Antigravity logo colors, Orchestrator planner→executor display, live quota gauges, local session + subagent cost estimation, and a sculpted Antigravity Logo Trophy.

**English** | [한국어](./README.ko.md)

![antigravity-statusline live demo](./docs/demo.gif)

Built as the Antigravity CLI counterpart to [claude-statusline](https://github.com/jgoneit/claude-statusline) and [claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas), adapted specifically for `agy`'s JSON payload and workflow:

- 🧭 **Orchestrator-aware header**: displays planner→executor model pairs with per-level effort colors (`Orch Carbon high→Neon xhigh`), `cycle_mode` (`plan` / `auto` / `edits`), sandbox (`sbx`), Vim mode (`N`/`I`/`V`/`VL`), current folder, and cached git status (`+staged ~modified ↑ahead ↓behind`)
- 🌈 **Antigravity gradient gauges**: 10-cell half-block (`▌` 5% steps) Electric Blue → Emerald → Sun Yellow → Coral Red gauges for `ctx`, `5h`, and `7d`, automatically selecting `gemini-*` vs `3p-*` quota buckets based on the active model
- 💸 **Live session + subagent cost estimation (`~$X.XX`)**: uses `agy`'s native `.cost.total_usd` whenever reported, and automatically falls back to a fast fingerprint-cached local estimator across `transcript.jsonl` + all recursively spawned subagents (including a workaround for `agy` v1.5.32's `.gemini/antigravity` vs `.gemini/antigravity-cli` `transcript_path` bug)
- 🏆 **Sculpted 15×4 Antigravity Logo Trophy**: half-block arch mounted on a stepped gold `· AGY ·` plinth with a subtle 2-second corner starlight shimmer (`✧` ↔ `✦`), auto-hidden gracefully when the terminal is narrow
- 🎄 **Bonus Christmas theme included**: ships with `xmas-statusline.sh` — an animated pure-ASCII winter snow, snowman, Santa, and sleigh scene adapted for `agy`

## 🚀 Quickstart

```bash
git clone https://github.com/jgoneit/antigravity-statusline.git
ln -s "$PWD/antigravity-statusline/antigravity-statusline.sh" ~/.gemini/antigravity-cli/antigravity-statusline.sh
```

Then register it in `~/.gemini/antigravity-cli/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.gemini/antigravity-cli/antigravity-statusline.sh",
    "enabled": true
  }
}
```

Start or continue an `agy` session — your new status line appears immediately below the prompt box.

## 📋 Requirements

- 🐚 **bash**: compatible with stock macOS bash 3.2+
- 🔧 **[jq](https://jqlang.github.io/jq/)**: `brew install jq` / `sudo apt install jq`
- 🎨 **A color terminal**: truecolor (24-bit) is auto-detected, with a curated 256-color fallback
- 🚀 **Google Antigravity CLI (`agy`)**: pipes session state JSON to `stdin` (including `terminal_width`, `quota`, `context_window`, and `transcript_path`)

## ⚙️ Configuration

| Variable | Values | Effect |
|---|---|---|
| `STATUSLINE_COLOR` | `truecolor` \| `256` | Force color depth (auto-detected otherwise) |
| `AGY_TROPHY` | `0` | Rows only — hide the right-side Antigravity Logo Trophy |
| `AGY_TROPHY_STATIC` | `1` | Disable the 2-second corner starlight shimmer |
| `AGY_MARGIN` | number (default `6`) | Columns kept free at the right edge; raise if a row wraps |
| `AGY_COST_PREFIX` | string (default `~`) | Prefix on locally estimated non-zero USD (`AGY_COST_PREFIX=""` hides `~`) |
| `STATUSLINE_DEMO_PCT` | `0`–`100` | Screenshot helper: fill every gauge to this percent |
| `AGY_NOW` | epoch seconds | Testing: pretend it is this second |
| `AGY_STATUSLINE_DUMP` | file path | Debug: write raw `stdin` JSON payload to this path |

Set them in front of the command in `~/.gemini/antigravity-cli/settings.json`, e.g.:

```json
"command": "AGY_COST_PREFIX='' AGY_MARGIN=8 ~/.gemini/antigravity-cli/antigravity-statusline.sh"
```

## 👀 What it shows

![antigravity-statusline screenshot](./docs/screenshot.png)

| Row | Shows |
|---|---|
| `Orch Carbon high→Neon xhigh  auto sbx  antigravity-statusline  main +1 ~2` | Model / Orchestrator pair + effort colors, mode & sandbox/Vim badges, current folder, git branch + `+staged ~modified ↑ahead ↓behind` |
| `ctx █████▌░░░░  58%  ·  ~$1.84  ·  ⧗ 00h 47m  ·  sub:1  ·  bg:1` | Context usage gauge, session + subagent USD spend, exact elapsed session time, running subagent count (`sub:N`), background task count (`bg:N`) |
| `5h  ██▌░░░░░░░  23%  ·  ⧗ 02h 39m` | 5-hour quota bucket (`gemini-5h` or `3p-5h`) usage and time until reset |
| `7d  ███████▌░░  76%  ·  ⧗ Sun 10:06` | Weekly quota bucket (`gemini-weekly` or `3p-weekly`) usage and local reset time |

Before the first response completes, `5h`/`7d` show a dim `--%` placeholder so rows never jump once quota snapshots arrive.

## 🎄 Bonus: Christmas winter theme (`xmas-statusline.sh`)

![antigravity-statusline xmas screenshot](./docs/xmas-screenshot.png)

The repo also includes `xmas-statusline.sh` — the `agy` port of [claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas) with the same Orchestrator badges, quota bucket routing, and local transcript cost estimation, paired with falling snow, a growing snowman, Santa, a lit tree, and a flying sleigh.

```bash
ln -s "$PWD/antigravity-statusline/xmas-statusline.sh" ~/.gemini/antigravity-cli/xmas-statusline.sh
```

Point `"command"` in `~/.gemini/antigravity-cli/settings.json` to `~/.gemini/antigravity-cli/xmas-statusline.sh`. Extra knobs for the Christmas theme: `XMAS_SCENE=0`, `XMAS_MARGIN=N`, `XMAS_NOW=<epoch>`.

## 💸 How local cost estimation works

On consumer Google AI Pro / Ultra subscriptions (and external `agy` builds where server-side cost accounting is disabled), `agy` omits the `.cost` object from status line payloads.

1. **Native cost first**: If `agy` reports a positive `.cost.total_usd` (or `.cost.total_cost_usd`), that value is shown directly (`$0.42` when `estimated: false`, `~$0.42` when `estimated: true`).
2. **Transcript tree + subagents**: When `.cost` is absent or `0`, the script reads `transcript.jsonl` and recursively discovers all child conversations spawned via `invoke_subagent` (capped at 64 transcripts, strict UUID path construction), summing every `PLANNER_RESPONSE` and token-bearing `CHECKPOINT` step per model (`input_tokens` is uncached-only and `output_tokens` already includes thinking tokens in `agy`).
3. **`agy` v1.5.32 `transcript_path` workaround**: When `agy` passes `~/.gemini/antigravity/brain/...` (missing `-cli`) while writing logs to `~/.gemini/antigravity-cli/brain/...`, the script automatically resolves the readable `-cli` file before computing both session duration (`⧗`) and cost.
4. **Fast caching & resilience**: A per-session cache in `$TMPDIR` stores a `stat -L` existence/size/mtime fingerprint across the entire transcript tree (written atomically via `mktemp` + `mv`), keeping warm refreshes around ~25 ms, and uses `jq -Rrn` + `fromjson?` so a mid-write trailing JSONL line never breaks rendering.
5. **Single-turn fallback**: If no transcript file is readable yet, falls back to `context_window.current_usage`.

<details>
<summary>📊 API list-price table used for local estimation (USD per 1M tokens)</summary>

| Model family | Uncached Input | Cache Read | Output (incl. thinking) |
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

## 🎬 Regenerating the demo media

The GIF and screenshots are rendered directly from real script output (never mocked up):

```bash
uv run --with pillow python docs/render_demo.py
```

It creates a temporary mock git workspace and `transcript.jsonl`, runs both scripts, parses ANSI 24-bit fg/bg colors and half-block pixels, and renders macOS terminal frames (Menlo + Apple Symbols).

## ☀️ See also

- [claude-statusline](https://github.com/jgoneit/claude-statusline): summer sunset status line for Claude Code
- [claude-statusline-xmas](https://github.com/jgoneit/claude-statusline-xmas): animated Christmas status line for Claude Code

## 📄 License

[MIT](./LICENSE)
