#!/bin/bash
#
# agy-xmas-statusline — Antigravity CLI port of claude-statusline-xmas.
#
# Four rows (identity · ctx · 5h · 7d) in pine / snow / candle gold / holly red,
# adapted for Antigravity CLI JSON payloads (Orchestrator planner→executor,
# cycle_mode, gemini/3p quota buckets, transcript duration, terminal_width),
# plus the pure-ASCII winter scene to the right of the rows.
#
# Settings (~/.gemini/antigravity-cli/settings.json):
#   "statusLine": {
#     "type": "command",
#     "command": "~/.gemini/antigravity-cli/xmas-statusline.sh",
#     "padding": 0,
#     "enabled": true
#   }
#
# Env knobs:
#   STATUSLINE_COLOR=truecolor|256   force colour depth (auto-detected otherwise)
#   XMAS_SCENE=0                     rows only, no animated scene
#   XMAS_MARGIN=N                    columns kept free at the right edge (default 6)
#   XMAS_NOW=<epoch>                 testing: pretend it's this second (fast-forward)
#   STATUSLINE_DEMO_PCT=0..100       screenshots: fill every gauge to this percent
#   AGY_COST_PREFIX="~"              prefix on estimated non-zero USD (set "" to hide)
#   AGY_STATUSLINE_DUMP=<path>       debug: write raw stdin JSON to this path
#
# Requires: jq. bash 3.2 compatible (stock macOS).

input=$(cat)

if [ -n "${AGY_STATUSLINE_DUMP:-}" ]; then
  printf '%s\n' "$input" > "$AGY_STATUSLINE_DUMP" 2>/dev/null || true
fi

# Byte-oriented locale: keeps ${s:i:1} cheap on the scene strings and lets
# disp_width() count UTF-8 bytes itself. Output bytes pass through untouched,
# and printf '%.2f' / date stay locale-neutral.
export LC_ALL=C

RESET=$'\033[0m'
DIM=$'\033[2m'
ESC=$'\033'
CSI=$'\033['
US=$'\x1f'   # Unit Separator: a NON-whitespace field delimiter for `read`

# --- Detect color depth ---------------------------------------------------
case "${STATUSLINE_COLOR:-auto}" in
  truecolor|24bit) TRUECOLOR=1 ;;
  256|ansi)        TRUECOLOR=0 ;;
  *)
    case "$COLORTERM" in
      *truecolor*|*24bit*) TRUECOLOR=1 ;;
      *) case "$TERM" in *direct*) TRUECOLOR=1 ;; *) TRUECOLOR=0 ;; esac ;;
    esac ;;
esac

# --- Christmas palette ----------------------------------------------------
if [ "$TRUECOLOR" -eq 1 ]; then
  GRAD=( "38;2;34;139;69"   "38;2;56;168;88"  "38;2;110;196;128" "38;2;178;222;190" "38;2;236;244;240"
         "38;2;255;226;140" "38;2;255;196;84" "38;2;246;140;80"  "38;2;228;76;68"   "38;2;200;24;48" )
  C_MODEL=$'\033[38;2;232;52;64m'    # holly red
  C_DIR=$'\033[38;2;236;244;250m'    # snow
  C_GIT=$'\033[38;2;64;180;100m'     # pine
  C_STAGE=$'\033[38;2;255;204;84m'   # candle gold
  C_MOD=$'\033[38;2;232;52;64m'      # holly red
  C_MUTE=$'\033[38;2;140;156;176m'   # frost grey
  K_W="38;2;245;250;255"  # snow
  K_w="38;2;140;158;182"  # faint snow (small flakes)
  K_B="38;2;160;205;255"  # ice blue
  K_R="38;2;235;45;60"    # red
  K_G="38;2;46;170;84"    # pine
  K_Y="38;2;255;214;90"   # gold
  K_O="38;2;255;140;40"   # carrot
  K_b="38;2;170;118;74"   # reindeer brown
  K_k="38;2;110;114;128"  # coal
  K_P="38;2;255;110;180"  # pink bauble
else
  GRAD=( "38;5;29" "38;5;71" "38;5;114" "38;5;151" "38;5;255"
         "38;5;222" "38;5;221" "38;5;209" "38;5;203" "38;5;160" )
  C_MODEL=$'\033[38;5;196m'
  C_DIR=$'\033[38;5;255m'
  C_GIT=$'\033[38;5;71m'
  C_STAGE=$'\033[38;5;221m'
  C_MOD=$'\033[38;5;196m'
  C_MUTE=$'\033[38;5;109m'
  K_W="38;5;231"; K_w="38;5;247"; K_B="38;5;153"; K_R="38;5;196"; K_G="38;5;35"
  K_Y="38;5;221"; K_O="38;5;208"; K_b="38;5;137"; K_k="38;5;243"; K_P="38;5;211"
fi

# --- Pre-read Orchestrator planner/executor from settings.json if needed --
SETTINGS_FILE="${AGY_SETTINGS_FILE:-$HOME/.gemini/antigravity-cli/settings.json}"
CFG_ORCH_PLANNER=""
CFG_ORCH_EXECUTOR=""
case "$input" in
  *[Oo]rchestrator*)
    if [ -r "$SETTINGS_FILE" ]; then
      IFS="$US" read -r CFG_ORCH_PLANNER CFG_ORCH_EXECUTOR _CFG_END <<EOF
$(jq -j --arg sep "$US" '[ (.orchestrator.planner // ""), (.orchestrator.executor // ""), "_" ] | map(tostring) | join($sep)' "$SETTINGS_FILE" 2>/dev/null || printf '%s%s_' "$US" "$US")
EOF
    fi
    ;;
esac

# One clock read for the whole run (used for pricing cutover, git cache, duration, scene).
NOW=$(date +%s)
case "${XMAS_NOW:-}" in
  ''|*[!0-9]*) ;;
  *) [ "${#XMAS_NOW}" -le 18 ] && NOW=$((10#$XMAS_NOW)) ;;
esac

# --- Parse every field we need in a single jq pass ------------------------
# Split on US (0x1f), never on tabs, and append a trailing sentinel so bash 3.2
# never drops empty trailing fields.
IFS="$US" read -r MODEL_NAME MODEL_ID EFFORT ORCH_PLANNER ORCH_EXECUTOR ORCH_PHASE IS_ORCH \
  DIR USED REMAIN NATIVE_MICRO NATIVE_EST CU_MICRO COST_HINT_MODEL DURATION_MS SESSION_ID TRANSCRIPT_PATH TERM_WIDTH \
  CYCLE_MODE SANDBOX_ON VIM_MODE SUBAGENTS_RUN TASK_COUNT \
  RL5 RL5_REMAIN RL5_RESET RL7 RL7_REMAIN RL7_RESET _END <<EOF
$(printf '%s' "${input:-"{}"}" | jq -j \
  --arg sep "$US" \
  --arg cfg_p "$CFG_ORCH_PLANNER" \
  --arg cfg_e "$CFG_ORCH_EXECUTOR" \
  --argjson now "$NOW" '
  def iso_epoch:
    if type == "string" and length >= 20 then
      (sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | (try fromdateiso8601 catch null))
      | if type == "number" and . > 86400 then floor else null end
    else null end;

  def model_rates($m; $prompt; $ts):
    ($m | ascii_downcase) as $ml |
    if ($ml | test("carbon|argon|opus-5|opus 5")) then [4.0, 0.20, 20.0]
    elif ($ml | test("opus")) then [5.0, 0.50, 25.0]
    elif ($ml | test("neon")) then [3.0, 0.15, 15.0]
    elif ($ml | test("hydrogen")) then [1.5, 0.075, 7.5]
    elif ($ml | test("sonnet-5|sonnet 5")) then [2.0, 0.10, 10.0]
    elif ($ml | test("sonnet")) then [3.0, 0.30, 15.0]
    elif ($ml | test("haiku")) then [1.0, 0.10, 5.0]
    elif ($ml | test("3\\.8-flash|3\\.8 flash")) then
      (if ($ts >= "2027-01-01") then [1.5, 0.15, 7.5] else [0.75, 0.075, 3.75] end)
    elif ($ml | test("flash-lite")) then [0.10, 0.01, 0.40]
    elif ($ml | test("flash")) then [0.30, 0.0375, 2.50]
    elif ($ml | test("3\\.1-pro|3-pro|3\\.1 pro")) then
      (if ($prompt > 200000) then [4.0, 0.40, 18.0] else [2.0, 0.20, 12.0] end)
    elif ($ml | test("2\\.5-pro|2\\.5 pro")) then [1.25, 0.31, 10.0]
    else [3.0, 0.15, 15.0] end;

  ((.model.display_name // "") | tostring) as $raw_model_name |
  ((.model.display_name // .model.id // "Antigravity") | tostring) as $model_name |
  ((.model.id // "") | tostring) as $model_id |
  ((.model.effort // .effort.level // "") | tostring) as $effort |
  (($model_name + " " + $model_id) | test("orchestrator"; "i")) as $model_is_orch |
  ((.orchestrator.planner // .model.planner // (if $model_is_orch then $cfg_p else "" end)) | tostring) as $orch_p |
  ((.orchestrator.executor // .model.executor // (if $model_is_orch then $cfg_e else "" end)) | tostring) as $orch_e |
  ((.orchestrator.phase // .orchestrator.role // .orchestrator.active // "") | tostring) as $orch_phase |
  ($model_is_orch or ($orch_p != "") or ($orch_e != "")) as $is_orch |

  (if $model_id != "" and $raw_model_name != "" then ($model_id + " " + $raw_model_name)
   elif $model_id != "" then $model_id
   else $raw_model_name end) as $model_pair |
  (if $is_orch then
     (if ($orch_phase | test("exec"; "i")) and $orch_e != "" then $orch_e
      elif $orch_p != "" then $orch_p
      else $model_pair end)
   else $model_pair end) as $cost_model |
  (if $now >= 1798761600 then "2027-01-01" else "2026-01-01" end) as $now_ts |
  ((if (.cost | type) == "object" then (.cost.total_usd // .cost.total_cost_usd // null) else null end)
   | if type == "number" and . > 0 and . < 1e12 then
       ((. * 1000000) | round | if . < 1 then 1 else . end | tostring)
     else "" end) as $native_micro |
  (if (.cost | type) == "object" and .cost.estimated == true then "1" else "0" end) as $native_est |
  (if (.context_window.current_usage | type) == "object" then
     .context_window.current_usage as $cu |
     ((($cu.input_tokens // 0) | if type == "number" and . > 0 then . else 0 end)
      + (($cu.cache_creation_input_tokens // 0) | if type == "number" and . > 0 then . else 0 end)) as $in |
     (($cu.cache_read_input_tokens // 0) | if type == "number" and . > 0 then . else 0 end) as $cr |
     (($cu.output_tokens // 0) | if type == "number" and . > 0 then . else 0 end) as $out |
     model_rates($cost_model; ($in + $cr); $now_ts) as $r |
     (($in * $r[0] + $cr * $r[1] + $out * $r[2])
      | if . > 0 and . < 1e18 then (round | if . < 1 then 1 else . end) else 0 end)
   else 0 end) as $cu_micro |

  (if $is_orch and $orch_p != "" then $orch_p else ($model_name + " " + $model_id) end) as $qhint |
  (if ($qhint | test("claude|opus|sonnet|haiku|gpt"; "i")) then "3p" else "gemini" end) as $grp |
  ((.quota[$grp + "-5h"] | if type == "object" and .disabled != true then . else null end)
   // ((.quota // {}) | to_entries | map(select((.value.disabled != true) and (.key | test("5h|five"; "i")))) | .[0].value)
   // null) as $b5 |
  ((.quota[$grp + "-weekly"] | if type == "object" and .disabled != true then . else null end)
   // ((.quota // {}) | to_entries | map(select((.value.disabled != true) and (.key | test("week|7d"; "i")))) | .[0].value)
   // null) as $b7 |

  [
    $model_name,
    $model_id,
    $effort,
    $orch_p,
    $orch_e,
    $orch_phase,
    (if $is_orch then "1" else "0" end),
    (.workspace.current_dir // .cwd // "."),
    (.context_window.used_percentage // 0 | if type == "number" then floor else 0 end),
    (.context_window.remaining_percentage // 100 | if type == "number" then floor else 100 end),
    $native_micro,
    $native_est,
    $cu_micro,
    $cost_model,
    (.cost.total_duration_ms // "" | if type == "number" then floor else "" end),
    (.session_id // .conversation_id // "nosession"),
    ((.transcript_path // "") | if type == "string" and ((contains("\n") or contains("\r") or contains($sep)) | not) then . else "" end),
    (.terminal_width // "" | if type == "number" then floor else "" end),
    (.cycle_mode // ""),
    (if .sandbox.enabled == true then "1" else "0" end),
    (.vim.mode // ""),
    (if (.subagents | type) == "array" then ([.subagents[] | select(.status == "running")] | length) else 0 end),
    (.task_count // 0 | if type == "number" then floor else 0 end),
    (if ($b5 | type) == "object" and ($b5.remaining_fraction | type) == "number" then
       (((1 - $b5.remaining_fraction) * 100) | round | if . < 0 then 0 elif . > 100 then 100 else . end)
     elif (.rate_limits.five_hour.used_percentage | type) == "number" then
       (.rate_limits.five_hour.used_percentage | floor)
     else "" end),
    (if ($b5 | type) == "object" and ($b5.reset_in_seconds | type) == "number" and $b5.reset_in_seconds > 0 then
       ($b5.reset_in_seconds | floor)
     else "" end),
    ((if ($b5 | type) == "object" then ($b5.reset_time | iso_epoch) else null end)
     // (if (.rate_limits.five_hour.resets_at | type) == "number" then (.rate_limits.five_hour.resets_at | floor) else null end)
     // ""),
    (if ($b7 | type) == "object" and ($b7.remaining_fraction | type) == "number" then
       (((1 - $b7.remaining_fraction) * 100) | round | if . < 0 then 0 elif . > 100 then 100 else . end)
     elif (.rate_limits.seven_day.used_percentage | type) == "number" then
       (.rate_limits.seven_day.used_percentage | floor)
     else "" end),
    (if ($b7 | type) == "object" and ($b7.reset_in_seconds | type) == "number" and $b7.reset_in_seconds > 0 then
       ($b7.reset_in_seconds | floor)
     else "" end),
    ((if ($b7 | type) == "object" then ($b7.reset_time | iso_epoch) else null end)
     // (if (.rate_limits.seven_day.resets_at | type) == "number" then (.rate_limits.seven_day.resets_at | floor) else null end)
     // ""),
    "_"
  ] | map(tostring | gsub("\r|\n|" + $sep; " ")) | join($sep)' 2>/dev/null || \
  printf '%s' "Antigravity${US}${US}${US}${US}${US}${US}0${US}.${US}0${US}100${US}${US}0${US}0${US}${US}${US}nosession${US}${US}${US}${US}0${US}${US}0${US}0${US}${US}${US}${US}${US}${US}${US}_")
EOF

[ -n "$MODEL_NAME" ] || MODEL_NAME="Antigravity"
[ -n "$DIR" ] || DIR="."
case "$NATIVE_MICRO" in ''|*[!0-9]*) NATIVE_MICRO="" ;; esac
case "$CU_MICRO"     in ''|*[!0-9]*) CU_MICRO=0 ;; esac
SESSION_ID=${SESSION_ID//[!A-Za-z0-9_-]/}   # becomes part of /tmp file names
[ -n "$SESSION_ID" ] || SESSION_ID=nosession

case "${STATUSLINE_DEMO_PCT:-}" in
  ''|*[!0-9]*) ;;
  *) USED=$STATUSLINE_DEMO_PCT; RL5=$STATUSLINE_DEMO_PCT; RL7=$STATUSLINE_DEMO_PCT ;;
esac

# === Model & effort parsing helpers (bash 3.2, no subshells) ==============
lower_effort() {
  case "$1" in
    low|LOW|Low)                               MP_TMP="low" ;;
    medium|MEDIUM|Medium)                      MP_TMP="medium" ;;
    high|HIGH|High)                            MP_TMP="high" ;;
    xhigh|XHIGH|XHigh|Xhigh|extra|EXTRA|Extra) MP_TMP="xhigh" ;;
    max|MAX|Max)                               MP_TMP="max" ;;
    *)                                         MP_TMP="" ;;
  esac
}

effort_color() {
  case "$1" in
    low)       EC="$C_MUTE"  ;;
    medium)    EC="$C_DIR"   ;;
    high)      EC="$C_STAGE" ;;
    xhigh|max) EC="$C_MOD"   ;;
    *)         EC="$C_MUTE"  ;;
  esac
}

parse_model_parts() {
  local raw=$1 eff_cand
  MP_FULL=$raw
  MP_EFF=""
  case "$raw" in
    *" ("*")")
      eff_cand=${raw##* (}
      eff_cand=${eff_cand%)}
      lower_effort "$eff_cand"
      if [ -n "$MP_TMP" ]; then
        MP_EFF=$MP_TMP
        MP_FULL=${raw% (*)}
      fi
      ;;
  esac
  MP_SHORT=$MP_FULL
  case "$MP_SHORT" in
    "Gemini 4 "*)   MP_SHORT=${MP_SHORT#"Gemini 4 "} ;;
    "Gemini 3.8 "*) MP_SHORT=${MP_SHORT#"Gemini 3.8 "} ;;
    "Gemini 3.7 "*) MP_SHORT=${MP_SHORT#"Gemini 3.7 "} ;;
    "Gemini 3.6 "*) MP_SHORT=${MP_SHORT#"Gemini 3.6 "} ;;
    "Gemini 3.1 "*) MP_SHORT=${MP_SHORT#"Gemini 3.1 "} ;;
    "Gemini "*)     MP_SHORT=${MP_SHORT#"Gemini "} ;;
    "Claude "*)     MP_SHORT=${MP_SHORT#"Claude "} ;;
  esac
}

# === bar: a percentage -> 10-cell gradient gauge (half-cell resolution) ===
bar() {
  local pct=$1 out="" i n halves
  [ -z "$pct" ] && pct=0
  [ "$pct" -lt 0 ]   && pct=0
  [ "$pct" -gt 100 ] && pct=100
  halves=$(( (pct + 2) / 5 )); [ "$halves" -gt 20 ] && halves=20

  for i in 0 1 2 3 4 5 6 7 8 9; do
    n=$(( halves - i * 2 ))
    if   [ "$n" -ge 2 ]; then out="${out}${ESC}[${GRAD[$i]}m█"
    elif [ "$n" -eq 1 ]; then out="${out}${ESC}[${GRAD[$i]}m▌"
    else                      out="${out}${DIM}${ESC}[${GRAD[$i]}m░"
    fi
  done
  printf '%s%s' "$out" "$RESET"
}

# === fmt_reset: epoch + strftime fmt -> local time (BSD date, then GNU) ===
fmt_reset() {
  local epoch=$1 fmt=$2
  LC_TIME=C date -r "$epoch" +"$fmt" 2>/dev/null || \
  LC_TIME=C date -d "@$epoch" +"$fmt" 2>/dev/null
}

# === fmt_remain: seconds-until -> "HHh MMm" ================================
fmt_remain() {
  local s=$1
  [ "$s" -lt 0 ] && s=0
  printf '%02dh %02dm' "$((s/3600))" "$(((s%3600)/60))"
}

# === gauge_row: "<label> <bar>  <pct>%<trailing>" -> $GROW ================
gauge_row() {
  local label=$1 pct=$2 trailing=$3 labelpad pctpad idx
  printf -v labelpad '%-3s' "$label"
  if [ -n "$pct" ]; then
    printf -v pctpad '%3d' "$pct"
    idx=$((pct * 10 / 100)); [ "$idx" -gt 9 ] && idx=9
    GROW="${C_MUTE}${labelpad}${RESET} $(bar "$pct")  ${ESC}[${GRAD[$idx]}m${pctpad}%${RESET}${trailing}"
  else
    printf -v pctpad '%3s' '--'
    GROW="${C_MUTE}${labelpad}${RESET} $(bar 0)  ${DIM}${pctpad}%${RESET}${trailing}"
  fi
}

# === git_segment: branch + staged/modified/ahead/behind, 5s cache =========
git_segment() {
  local dir=$1 cache="/tmp/agy-xmas-statusline-git-$2" mtime stale=1
  if [ -f "$cache" ]; then
    mtime=$(stat -f %m "$cache" 2>/dev/null || stat -c %Y "$cache" 2>/dev/null || echo 0)
    [ $((NOW - mtime)) -le 5 ] && stale=0
  fi
  if [ "$stale" -eq 1 ]; then
    if git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
      local b s m ah bh
      b=$(git -C "$dir" branch --show-current 2>/dev/null)
      s=$(git -C "$dir" diff --cached --numstat 2>/dev/null | wc -l | tr -d ' ')
      m=$(git -C "$dir" diff --numstat 2>/dev/null | wc -l | tr -d ' ')
      ah=$(git -C "$dir" rev-list --count @{u}..HEAD 2>/dev/null)
      bh=$(git -C "$dir" rev-list --count HEAD..@{u} 2>/dev/null)
      printf '%s\n' "${b}${US}${s}${US}${m}${US}${ah}${US}${bh}" > "$cache"
    else
      printf '%s\n' "${US}${US}${US}${US}" > "$cache"
    fi
  fi
  IFS="$US" read -r GIT_BRANCH GIT_STAGED GIT_MODIFIED GIT_AHEAD GIT_BEHIND < "$cache"
}

# --- Format Model / Orchestrator display ----------------------------------
MODEL_DISPLAY=""
if [ "$IS_ORCH" = "1" ]; then
  if [ -n "$ORCH_PLANNER" ] && [ -n "$ORCH_EXECUTOR" ]; then
    parse_model_parts "$ORCH_PLANNER"
    P_FULL=$MP_FULL; P_SHORT=$MP_SHORT; P_EFF=$MP_EFF
    parse_model_parts "$ORCH_EXECUTOR"
    E_FULL=$MP_FULL; E_SHORT=$MP_SHORT; E_EFF=$MP_EFF

    if [ "$P_FULL" = "$E_FULL" ] && [ "$P_EFF" = "$E_EFF" ]; then
      effort_color "$P_EFF"
      MODEL_DISPLAY="${C_MODEL}${P_FULL}${RESET}${P_EFF:+ ${EC}${P_EFF}${RESET}}"
    elif [ "$P_SHORT" = "$E_SHORT" ] && [ -n "$P_EFF" ] && [ -n "$E_EFF" ]; then
      effort_color "$P_EFF"; P_EC=$EC
      effort_color "$E_EFF"; E_EC=$EC
      MODEL_DISPLAY="${C_STAGE}Orch${RESET} ${C_MODEL}${P_SHORT}${RESET} ${P_EC}${P_EFF}${RESET}${C_MUTE}→${RESET}${E_EC}${E_EFF}${RESET}"
    else
      effort_color "$P_EFF"; P_EC=$EC
      effort_color "$E_EFF"; E_EC=$EC
      MODEL_DISPLAY="${C_STAGE}Orch${RESET} ${C_MODEL}${P_SHORT}${RESET}${P_EFF:+ ${P_EC}${P_EFF}${RESET}}${C_MUTE}→${RESET}${C_MODEL}${E_SHORT}${RESET}${E_EFF:+ ${E_EC}${E_EFF}${RESET}}"
    fi
  elif [ -n "$ORCH_PLANNER" ]; then
    parse_model_parts "$ORCH_PLANNER"
    effort_color "$MP_EFF"
    MODEL_DISPLAY="${C_STAGE}Orch${RESET} ${C_MODEL}${MP_SHORT}${RESET}${MP_EFF:+ ${EC}${MP_EFF}${RESET}}"
  else
    case "$MODEL_NAME" in
      *" ("*")")
        orch_inner=${MODEL_NAME##* (}
        orch_inner=${orch_inner%)}
        MODEL_DISPLAY="${C_STAGE}Orch${RESET} ${C_MODEL}${orch_inner}${RESET}"
        ;;
      *)
        MODEL_DISPLAY="${C_STAGE}Orch${RESET}"
        ;;
    esac
  fi
  if [ -n "$ORCH_PHASE" ]; then
    MODEL_DISPLAY="${MODEL_DISPLAY} ${DIM}[${ORCH_PHASE}]${RESET}"
  fi
else
  parse_model_parts "$MODEL_NAME"
  eff_norm=""
  if [ -n "$EFFORT" ]; then
    lower_effort "$EFFORT"
    eff_norm=${MP_TMP:-$EFFORT}
  else
    eff_norm=$MP_EFF
  fi
  EFFORT_DISPLAY=""
  if [ -n "$eff_norm" ]; then
    effort_color "$eff_norm"
    EFFORT_DISPLAY=" ${EC}${eff_norm}${RESET}"
  fi
  MODEL_DISPLAY="${C_MODEL}${MP_FULL}${RESET}${EFFORT_DISPLAY}"
fi

# --- Compact Antigravity mode / sandbox / vim badges ----------------------
MODE_DISPLAY=""
case "$CYCLE_MODE" in
  plan)         MODE_DISPLAY="  ${C_STAGE}plan${RESET}" ;;
  auto)         MODE_DISPLAY="  ${C_GIT}auto${RESET}" ;;
  accept-edits) MODE_DISPLAY="  ${C_MUTE}edits${RESET}" ;;
esac
if [ "$SANDBOX_ON" = "1" ]; then
  if [ -n "$MODE_DISPLAY" ]; then
    MODE_DISPLAY="${MODE_DISPLAY} ${C_GIT}sbx${RESET}"
  else
    MODE_DISPLAY="  ${C_GIT}sbx${RESET}"
  fi
fi
if [ -n "$VIM_MODE" ]; then
  case "$VIM_MODE" in
    NORMAL)      vim_tag="${C_STAGE}N${RESET}" ;;
    INSERT)      vim_tag="${C_GIT}I${RESET}" ;;
    VISUAL)      vim_tag="${C_MOD}V${RESET}" ;;
    "VISUAL LINE") vim_tag="${C_MOD}VL${RESET}" ;;
    *)           vim_tag="${C_MUTE}${VIM_MODE}${RESET}" ;;
  esac
  if [ -n "$MODE_DISPLAY" ]; then
    MODE_DISPLAY="${MODE_DISPLAY} ${vim_tag}"
  else
    MODE_DISPLAY="  ${vim_tag}"
  fi
fi

# --- Directory & Git ------------------------------------------------------
git_segment "$DIR" "$SESSION_ID"
DIR_NAME="${DIR##*/}"
[ -n "$DIR_NAME" ] || DIR_NAME="/"

GIT_DISPLAY=""
if [ -n "$GIT_BRANCH" ]; then
  GIT_DISPLAY="  ${C_GIT}${GIT_BRANCH}${RESET}"
  [ "${GIT_STAGED:-0}"   -gt 0 ] 2>/dev/null && GIT_DISPLAY="${GIT_DISPLAY} ${C_STAGE}+${GIT_STAGED}${RESET}"
  [ "${GIT_MODIFIED:-0}" -gt 0 ] 2>/dev/null && GIT_DISPLAY="${GIT_DISPLAY} ${C_MOD}~${GIT_MODIFIED}${RESET}"
  [ "${GIT_AHEAD:-0}"    -gt 0 ] 2>/dev/null && GIT_DISPLAY="${GIT_DISPLAY} ${C_GIT}↑${GIT_AHEAD}${RESET}"
  [ "${GIT_BEHIND:-0}"   -gt 0 ] 2>/dev/null && GIT_DISPLAY="${GIT_DISPLAY} ${C_MOD}↓${GIT_BEHIND}${RESET}"
fi

# --- Resolve agy CLI transcript_path bug (.gemini/antigravity -> .gemini/antigravity-cli) ---
if [ -n "$TRANSCRIPT_PATH" ] && [ ! -r "$TRANSCRIPT_PATH" ]; then
  case "$TRANSCRIPT_PATH" in
    */.gemini/antigravity/brain/*)
      _alt_tp="${TRANSCRIPT_PATH%/.gemini/antigravity/brain/*}/.gemini/antigravity-cli/brain/${TRANSCRIPT_PATH##*/.gemini/antigravity/brain/}"
      [ -f "$_alt_tp" ] && [ -r "$_alt_tp" ] && TRANSCRIPT_PATH="$_alt_tp"
      ;;
  esac
fi

# --- Session duration (DURATION_MS -> transcript created_at -> cache) -----
if [ -n "$DURATION_MS" ]; then
  case "$DURATION_MS" in
    ''|*[!0-9]*) DURATION_SEC=0 ;;
    *)          DURATION_SEC=$((DURATION_MS / 1000)) ;;
  esac
elif [ "$SESSION_ID" = "nosession" ] && [ ! -r "$TRANSCRIPT_PATH" ]; then
  DURATION_SEC=0
else
  START_CACHE="/tmp/agy-xmas-statusline-start-$SESSION_ID"
  START_KIND=""
  START_EP=""
  if [ -f "$START_CACHE" ]; then
    read -r START_KIND START_EP < "$START_CACHE"
  fi
  if [ -z "$START_EP" ] || { [ "$START_KIND" = "approx" ] && [ -r "$TRANSCRIPT_PATH" ]; }; then
    if [ -r "$TRANSCRIPT_PATH" ]; then
      t_ep=$(head -n 1 "$TRANSCRIPT_PATH" 2>/dev/null | \
        jq -r '.created_at // "" | sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | (try fromdateiso8601 catch "")' 2>/dev/null)
      case "$t_ep" in
        ''|*[!0-9]*) ;;
        *)
          if [ "$t_ep" -gt 86400 ]; then
            START_KIND="exact"
            START_EP="$t_ep"
            printf '%s %s\n' "$START_KIND" "$START_EP" > "$START_CACHE"
          fi
          ;;
      esac
    fi
    if [ -z "$START_EP" ]; then
      START_KIND="approx"
      START_EP="$NOW"
      printf '%s %s\n' "$START_KIND" "$START_EP" > "$START_CACHE"
    fi
  fi
  case "$START_EP" in
    ''|*[!0-9]*) DURATION_SEC=0 ;;
    *)
      DURATION_SEC=$((NOW - START_EP))
      [ "$DURATION_SEC" -lt 0 ] && DURATION_SEC=0
      ;;
  esac
fi

# === Local estimated cost (transcript tree + subagents, fingerprint cache) ===
STAT_MODE=""
transcript_fp() {
  local p mask="" st=""
  FP=""
  FP_EXISTING=()
  for p in "$@"; do
    if [ -r "$p" ]; then
      mask="${mask}1"
      FP_EXISTING+=("$p")
    else
      mask="${mask}0"
    fi
  done
  if [ "${#FP_EXISTING[@]}" -gt 0 ]; then
    if [ -z "$STAT_MODE" ]; then
      if stat -L -f '%z:%m' -- / >/dev/null 2>&1; then STAT_MODE="bsd"; else STAT_MODE="gnu"; fi
    fi
    if [ "$STAT_MODE" = "bsd" ]; then
      st=$(stat -L -f '%z:%m' -- "${FP_EXISTING[@]}" 2>/dev/null) || { FP=""; return 1; }
    else
      st=$(stat -L -c '%s:%Y' -- "${FP_EXISTING[@]}" 2>/dev/null) || { FP=""; return 1; }
    fi
    st=${st//$'\n'/,}
  fi
  FP="${#@}:${mask}:${st}"
  return 0
}

estimate_transcript_cost() {
  local tpath=$1 sid=$2 hint_model=$3 pfx=$4
  EST_MICRO=""
  [ -n "$tpath" ] && [ -r "$tpath" ] || return 1
  case "$tpath" in *$'\n'*|*$'\r'*) return 1 ;; esac

  local cache_dir="${TMPDIR:-/tmp}"
  cache_dir="${cache_dir%/}"
  [ -d "$cache_dir" ] && [ -w "$cache_dir" ] || cache_dir="/tmp"
  local cost_cache="${cache_dir}/${pfx}-cost-${sid}"

  if [ -f "$cost_cache" ] && [ ! -L "$cost_cache" ] && [ -O "$cost_cache" ]; then
    local c_line="" c_micro="" c_fp="" c_p=""
    local c_paths=()
    {
      IFS= read -r c_line
      while IFS= read -r c_p; do
        [ -n "$c_p" ] && c_paths+=("$c_p")
        [ "${#c_paths[@]}" -ge 65 ] && break
      done
    } < "$cost_cache"
    c_micro=${c_line%% *}
    c_fp=${c_line#* }
    [ "$c_fp" = "$c_line" ] && c_fp=""
    case "$c_micro" in ''|*[!0-9]*) c_micro="" ;; esac
    if [ -n "$c_micro" ] && [ -n "$c_fp" ] && [ "${#c_paths[@]}" -gt 0 ] && [ "${c_paths[0]}" = "$tpath" ]; then
      if transcript_fp "${c_paths[@]}" && [ "$FP" = "$c_fp" ]; then
        EST_MICRO="$c_micro"
        return 0
      fi
    fi
  fi

  local d1=${tpath%/*} d2 d3 brain_dir=""
  d2=${d1%/*}
  d3=${d2%/*}
  if [ "$d1" != "$tpath" ] && [ "${d1##*/}" = "logs" ] && [ "${d2##*/}" = ".system_generated" ] && [ "$d3" != "$d2" ] && [ "${d3%/*}" != "$d3" ]; then
    brain_dir=${d3%/*}
  fi

  local all_paths=("$tpath")
  local visited=$'\n'"$tpath"$'\n'
  local idx=0 cur sub_hits cid child
  while [ "$idx" -lt "${#all_paths[@]}" ] && [ "${#all_paths[@]}" -lt 64 ]; do
    cur="${all_paths[$idx]}"
    idx=$((idx + 1))
    if [ -n "$brain_dir" ] && [ -r "$cur" ]; then
      sub_hits=$(LC_ALL=C grep -F "Created the following subagent:" "$cur" 2>/dev/null || true)
      if [ -n "$sub_hits" ]; then
        while IFS= read -r cid; do
          [ -n "$cid" ] || continue
          child="${brain_dir}/${cid}/.system_generated/logs/transcript.jsonl"
          case "$visited" in
            *$'\n'"$child"$'\n'*) ;;
            *)
              [ "${#all_paths[@]}" -ge 64 ] && break
              visited="${visited}${child}"$'\n'
              all_paths+=("$child")
              ;;
          esac
        done <<EOF
$(printf '%s\n' "$sub_hits" | jq -Rr '
  fromjson?
  | select(type == "object" and .source == "MODEL" and .type == "GENERIC" and (.content | type == "string"))
  | .content
  | capture("^(?:Created At:[^\n]*\nCompleted At:[^\n]*\n)?Created the following subagent:\n\\{\\s*\"conversationId\":\\s*\"(?<id>[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\"")
  | .id
' 2>/dev/null)
EOF
      fi
    fi
  done

  transcript_fp "${all_paths[@]}" || return 1
  [ "${#FP_EXISTING[@]}" -gt 0 ] || return 1

  local est
  est=$(jq -Rrn --arg fb_model "$hint_model" '
    def model_rates($m; $prompt; $ts):
      ($m | ascii_downcase) as $ml |
      if ($ml | test("carbon|argon|opus-5|opus 5")) then [4.0, 0.20, 20.0]
      elif ($ml | test("opus")) then [5.0, 0.50, 25.0]
      elif ($ml | test("neon")) then [3.0, 0.15, 15.0]
      elif ($ml | test("hydrogen")) then [1.5, 0.075, 7.5]
      elif ($ml | test("sonnet-5|sonnet 5")) then [2.0, 0.10, 10.0]
      elif ($ml | test("sonnet")) then [3.0, 0.30, 15.0]
      elif ($ml | test("haiku")) then [1.0, 0.10, 5.0]
      elif ($ml | test("3\\.8-flash|3\\.8 flash")) then
        (if ($ts >= "2027-01-01") then [1.5, 0.15, 7.5] else [0.75, 0.075, 3.75] end)
      elif ($ml | test("flash-lite")) then [0.10, 0.01, 0.40]
      elif ($ml | test("flash")) then [0.30, 0.0375, 2.50]
      elif ($ml | test("3\\.1-pro|3-pro|3\\.1 pro")) then
        (if ($prompt > 200000) then [4.0, 0.40, 18.0] else [2.0, 0.20, 12.0] end)
      elif ($ml | test("2\\.5-pro|2\\.5 pro")) then [1.25, 0.31, 10.0]
      else [3.0, 0.15, 15.0] end;

    (if ($fb_model | length) > 0 then $fb_model else "gemini-4-hydrogen" end) as $default_model |
    (reduce (inputs | {f: input_filename, s: (fromjson? // empty)}) as $item (
      {micro: 0, file: "", last_model: $default_model};
      (if .file != $item.f then .file = $item.f | .last_model = $default_model else . end)
      | ($item.s) as $s
      | if ($s | type) == "object" then
          (if (($s.model // "") | type == "string" and length > 0) then .last_model = $s.model else . end)
          | if ($s.type == "PLANNER_RESPONSE" or ($s.type == "CHECKPOINT" and ($s.input_tokens != null or $s.output_tokens != null or $s.cache_read_tokens != null))) then
              (($s.input_tokens // 0) | if type == "number" and . > 0 then . else 0 end) as $in |
              (($s.cache_read_tokens // 0) | if type == "number" and . > 0 then . else 0 end) as $cr |
              (($s.output_tokens // 0) | if type == "number" and . > 0 then . else 0 end) as $out |
              model_rates(.last_model; ($in + $cr); (($s.created_at // "") | tostring)) as $r |
              .micro += ($in * $r[0] + $cr * $r[1] + $out * $r[2])
            else . end
        else . end
    )).micro
    | if . > 0 and . < 1e18 then (round | if . < 1 then 1 else . end) else 0 end
  ' "${FP_EXISTING[@]}" 2>/dev/null) || return 1

  case "$est" in ''|*[!0-9]*) return 1 ;; esac

  local tmp_c p
  tmp_c=$(mktemp "${cost_cache}.XXXXXX" 2>/dev/null)
  if [ -n "$tmp_c" ]; then
    {
      printf '%s %s\n' "$est" "$FP"
      for p in "${all_paths[@]}"; do printf '%s\n' "$p"; done
    } > "$tmp_c" && mv -f "$tmp_c" "$cost_cache" 2>/dev/null || rm -f "$tmp_c" 2>/dev/null
  fi
  EST_MICRO="$est"
  return 0
}

format_cost_micro() {
  local micro=${1:-0} is_est=${2:-0} pfx="" milli cents
  if [ "$micro" -le 0 ] 2>/dev/null; then
    COST_FMT='$0.00'
    return
  fi
  [ "$is_est" = "1" ] && pfx="${AGY_COST_PREFIX-~}"
  if [ "$micro" -lt 10000 ]; then
    milli=$(( (micro + 500) / 1000 ))
    [ "$milli" -lt 1 ] && milli=1
    if [ "$milli" -lt 10 ]; then
      printf -v COST_FMT '%s$0.%03d' "$pfx" "$milli"
      return
    fi
  fi
  cents=$(( (micro + 5000) / 10000 ))
  printf -v COST_FMT '%s$%d.%02d' "$pfx" "$((cents / 100))" "$((cents % 100))"
}

if [ -n "$NATIVE_MICRO" ] && [ "$NATIVE_MICRO" -gt 0 ] 2>/dev/null; then
  COST_MICRO=$NATIVE_MICRO
  COST_IS_EST=$NATIVE_EST
else
  EST_MICRO=""
  estimate_transcript_cost "$TRANSCRIPT_PATH" "$SESSION_ID" "$COST_HINT_MODEL" "agy-xmas-statusline" || true
  if [ -n "$EST_MICRO" ] && [ "$EST_MICRO" -gt 0 ] 2>/dev/null; then
    COST_MICRO=$EST_MICRO
  elif [ "${CU_MICRO:-0}" -gt 0 ] 2>/dev/null; then
    COST_MICRO=$CU_MICRO
  else
    COST_MICRO=0
  fi
  COST_IS_EST=1
fi

format_cost_micro "$COST_MICRO" "$COST_IS_EST"
printf -v DUR_FMT '%02dh %02dm' "$((DURATION_SEC / 3600))" "$(((DURATION_SEC % 3600) / 60))"

# --- Assemble the four rows -----------------------------------------------
ROW[0]="${MODEL_DISPLAY}${MODE_DISPLAY}  ${C_DIR}${DIR_NAME}${RESET}${GIT_DISPLAY}"

CTX_TRAIL="  ${DIM}·${RESET}  ${C_STAGE}${COST_FMT}${RESET}  ${DIM}·${RESET}  ${C_MUTE}⧗ ${DUR_FMT}${RESET}"
[ "${SUBAGENTS_RUN:-0}" -gt 0 ] 2>/dev/null && CTX_TRAIL="${CTX_TRAIL}  ${DIM}·${RESET}  ${C_GIT}sub:${SUBAGENTS_RUN}${RESET}"
[ "${TASK_COUNT:-0}"    -gt 0 ] 2>/dev/null && CTX_TRAIL="${CTX_TRAIL}  ${DIM}·${RESET}  ${C_STAGE}bg:${TASK_COUNT}${RESET}"
gauge_row "ctx" "$USED" "$CTX_TRAIL"
ROW[1]=$GROW

if [ -n "$RL5_REMAIN" ]; then
  t5="  ${DIM}·${RESET}  ${C_MUTE}⧗ $(fmt_remain "$RL5_REMAIN")${RESET}"
elif [ -n "$RL5_RESET" ]; then
  t5="  ${DIM}·${RESET}  ${C_MUTE}⧗ $(fmt_remain $((RL5_RESET - NOW)))${RESET}"
else
  t5="  ${DIM}·${RESET}  ${DIM}⧗ --h --m${RESET}"
fi
gauge_row "5h" "$RL5" "$t5"
ROW[2]=$GROW

if [ -n "$RL7_RESET" ]; then
  t7="  ${DIM}·${RESET}  ${C_MUTE}⧗ $(fmt_reset "$RL7_RESET" '%a %H:%M')${RESET}"
elif [ -n "$RL7_REMAIN" ]; then
  t7="  ${DIM}·${RESET}  ${C_MUTE}⧗ $(fmt_reset $((NOW + RL7_REMAIN)) '%a %H:%M')${RESET}"
else
  t7="  ${DIM}·${RESET}  ${DIM}⧗ --- --:--${RESET}"
fi
gauge_row "7d" "$RL7" "$t7"
ROW[3]=$GROW

# ==========================================================================
# The winter scene
# ==========================================================================
NROWS=4
SUB=3                       # pile levels per cell: RAMP[1..SUB], last = solid
RAMP=" _=#"                 # empty, dusting, layer, packed snow
PILE_ROWS=2                 # drifts may grow up to this many rows
HMAX=$((SUB * PILE_ROWS))   # max pile height of one column
SPAWN=8                     # % per column per second: a new flake in the top row
STICK=20                    # % of landing flakes that add a level to the pile
MELT=10                     # % per column per second: lose a level while melting
MELT_AT=85                  # ground this % full -> start thawing
SNOW_AT=15                  # thawed down to this % -> snow sticks again
GAP=3                       # blank columns between a row's text and the scene
MARGIN=${XMAS_MARGIN:-6}    # columns kept free at the far right
case $MARGIN in ''|*[!0-9]*) MARGIN=6 ;; esac

B80=$'\x80'; BBF=$'\xbf'; BE3=$'\xe3'; BED=$'\xed'; BF0=$'\xf0'; BF4=$'\xf4'

# strip_ansi STR -> $PLAIN   (drops every ESC[...m colour sequence)
strip_ansi() {
  local s=$1 out=""
  while :; do
    case $s in
      *"$CSI"*) out="$out${s%%"$CSI"*}"; s=${s#*"$CSI"}; s=${s#*m} ;;
      *)        PLAIN="$out$s"; return ;;
    esac
  done
}

# disp_width STR -> $WIDTH   (terminal columns of a UTF-8 string, C locale)
disp_width() {
  local s=$1 cont wide
  cont=${s//[!$B80-$BBF]/}
  wide=${s//[!$BE3-$BED$BF0-$BF4]/}
  WIDTH=$(( ${#s} - ${#cont} + ${#wide} ))
}

pile_policy() {
  local fill=$(( TOTAL * 100 / CAP ))
  case $MODE in
    snow) (( fill >= MELT_AT )) && MODE=melt ;;
    melt) (( fill <= SNOW_AT )) && MODE=snow ;;
  esac
}

snow_step() {
  local r c ch row new occ spawn wind

  # 1) everything falls one row. Bottom-up, so a flake moves once per step.
  for r in 3 2 1 0; do
    row=${S[r]}
    case $row in *[!\ ]*) ;; *) S[r+1]=$row; continue ;; esac
    new=""
    for ((c = 0; c < W; c++)); do
      ch=${row:c:1}
      if [[ $ch == " " ]]; then new="$new "; continue; fi
      occ=$(( (H[c] + SUB - 1) / SUB ))
      if (( r + 1 >= NROWS - occ )); then
        if [[ $MODE == snow ]] && (( H[c] < HMAX && RANDOM % 100 < STICK )); then
          H[c]=$(( H[c] + 1 ))
        fi
        new="$new "
      else
        new="$new$ch"
      fi
    done
    S[r+1]=$new
  done
  unset 'S[4]'

  # 2) fresh flakes in the top row (lighter while it's thawing)
  spawn=$SPAWN; [[ $MODE == melt ]] && spawn=$(( SPAWN / 2 ))
  new=""
  for ((c = 0; c < W; c++)); do
    if (( RANDOM % 100 < spawn )); then
      case $(( RANDOM % 6 )) in
        0|1) new="$new*" ;; 2|3) new="$new." ;; 4) new="$new+" ;; *) new="$new'" ;;
      esac
    else
      new="$new "
    fi
  done
  S[0]=$new

  # 3) wind: -1/0/+1, turning every 20 s; gusts shove whole rows sideways
  wind=$(( (NOW / 20) % 3 - 1 ))
  if (( wind != 0 )); then
    for r in 0 1 2 3; do
      (( RANDOM % 3 )) && continue
      if (( wind < 0 )); then S[r]="${S[r]:1} "; else S[r]=" ${S[r]:0:W-1}"; fi
    done
  fi

  # 4) settle: a column more than 2 levels above its neighbour slumps over
  for ((c = 1; c < W; c++)); do
    if   (( H[c-1] - H[c] > 2 )); then H[c-1]=$(( H[c-1] - 1 )); H[c]=$(( H[c] + 1 ))
    elif (( H[c] - H[c-1] > 2 )); then H[c]=$(( H[c] - 1 ));     H[c-1]=$(( H[c-1] + 1 ))
    fi
  done

  # 5) thaw
  if [[ $MODE == melt ]]; then
    for ((c = 0; c < W; c++)); do
      (( H[c] > 0 && RANDOM % 100 < MELT )) && H[c]=$(( H[c] - 1 ))
    done
  fi

  # 6) the season
  TOTAL=0
  for ((c = 0; c < W; c++)); do TOTAL=$(( TOTAL + H[c] )); done
  CAP=$(( W * HMAX ))
  pile_policy
  case $MODE in snow|melt) ;; *) MODE=snow ;; esac

  # 7) Santa sleigh: enters at the right edge, 2 columns a second, rests 40-80 s
  if (( SL_ON )); then
    SL_X=$(( SL_X - 2 ))
    if (( SL_X + ${#SL_G} < 0 )); then SL_ON=0; SL_NEXT=$(( NOW + 40 + RANDOM % 40 )); fi
  elif (( NOW >= SL_NEXT )); then
    SL_ON=1; SL_X=$W
  fi
}

OPAQUE=$'\001'
paint() {
  local r=$1 x=$2 g=$3 k=$4 i p ch og ok
  og=${OG[r]}; ok=${OK[r]}
  for ((i = 0; i < ${#g}; i++)); do
    ch=${g:i:1}
    if [[ $ch == " " ]]; then
      [[ ${k:i:1} == " " ]] && continue
      ch=$OPAQUE
    fi
    p=$(( x + i )); (( p < 0 || p >= W )) && continue
    og="${og:0:p}${ch}${og:p+1}"
    ok="${ok:0:p}${k:i:1}${ok:p+1}"
  done
  OG[r]=$og; OK[r]=$ok
}

render_row() {
  local r=$1 i=$2 out="" prev="" ch k e pile="" og=${OG[$1]} ok=${OK[$1]} sky=${S[$1]}
  (( r >= NROWS - PILE_ROWS )) && pile=${P[r]}
  for (( ; i < W; i++)); do
    ch=${og:i:1}
    if [[ $ch == "$OPAQUE" ]]; then
      out="$out "; continue
    elif [[ $ch != " " ]]; then
      k=${ok:i:1}
    else
      [ -n "$pile" ] && ch=${pile:i:1}
      if [[ $ch != " " ]]; then
        k=$PILE_INK
      else
        ch=${sky:i:1}
        case $ch in
          ' ') out="$out "; continue ;;
          '*') k=W ;; '+') k=B ;; *) k=w ;;
        esac
      fi
    fi
    case $k in
      W) e=$K_W ;; w) e=$K_w ;; B) e=$K_B ;; R) e=$K_R ;; G) e=$K_G ;;
      Y) e=$K_Y ;; O) e=$K_O ;; b) e=$K_b ;; k) e=$K_k ;; P) e=$K_P ;;
      L) case $(( (NOW + i + r) % 4 )) in 0) e=$K_R ;; 1) e=$K_Y ;; 2) e=$K_B ;; *) e=$K_P ;; esac ;;
      S) if (( NOW % 2 )); then e=$K_Y; else e=$K_W; fi ;;
      *) e=$K_W ;;
    esac
    [[ $e != "$prev" ]] && { out="$out${CSI}${e}m"; prev=$e; }
    out="$out$ch"
  done
  OUT="${out%"${out##*[! ]}"}"   # trim trailing blanks
}

# Sprites (glyph row / ink row). The sleigh flies right-to-left.
SL_G="o<'=<'=\\__/  * . +"
SL_K="RbbYbbYRRRR  Y W B"
TREE_G=( '   *   ' '  /o\  ' ' /*.o\ ' '/o.*.o\' )
TREE_K=( '   S   ' '  GLG  ' ' GLYLG ' 'GLYLYLG' )
SNOW_G=( ' _===_ ' ' (.,.) ' '<( : )>' ' ( : ) ' )
SNOW_K=( ' RRRRR ' ' WkOkW ' 'bWWkWWb' ' WWkWW ' )
SANTA_G=( '  /\*  ' ' {^.^} ' '<(www)>' ' _| |_ ' )
SANTA_K=( '  RRW  ' ' WkPkW ' 'RRWWWRR' ' kR Rk ' )
WAVE_G1=' {^.^}/'; WAVE_K1=' WkPkWR'
WAVE_G2='<(www) '; WAVE_K2='RRWWWR '

# --- Print ---------------------------------------------------------------
COLS=${TERM_WIDTH:-}
case $COLS in ''|0|*[!0-9]*) COLS=${COLUMNS:-0} ;; esac
case $COLS in ''|*[!0-9]*) COLS=0 ;; esac
for r in 0 1 2 3; do strip_ansi "${ROW[r]}"; disp_width "$PLAIN"; LW[r]=$WIDTH; done
minw=${LW[0]}
for r in 1 2 3; do (( LW[r] < minw )) && minw=${LW[r]}; done
GX0=$(( minw + GAP ))
W=$(( COLS - MARGIN - GX0 ))

if [ "${XMAS_SCENE:-1}" = 0 ] || (( W < 12 )); then
  for r in 0 1 2 3; do printf '%s\n' "${ROW[r]}"; done
  exit 0
fi

printf -v BLANK '%*s' "$W" ''
ZEROS=${BLANK// /0}

# --- load the scene (or start a fresh one) --------------------------------
STATE="/tmp/agy-xmas-statusline-scene-$SESSION_ID"
fresh=1
if [ -f "$STATE" ]; then
  { IFS= read -r hdr; IFS= read -r PILE; IFS= read -r S0; IFS= read -r S1
    IFS= read -r S2; IFS= read -r S3; } < "$STATE"
  read -r V LAST OW MODE SL_ON SL_X SL_NEXT <<EOF
$hdr
EOF
  if [[ $V == x1 ]] && [[ "$LAST$OW$SL_ON$SL_NEXT${SL_X#-}" != *[!0-9]* ]] \
     && [[ -n $OW && $PILE != *[!0-9]* ]] && (( ${#PILE} == OW )); then
    fresh=0
    if (( OW < W )); then
      d=$(( W - OW ))
      PILE="${ZEROS:0:d}$PILE"
      S0="${BLANK:0:d}$S0"; S1="${BLANK:0:d}$S1"; S2="${BLANK:0:d}$S2"; S3="${BLANK:0:d}$S3"
    elif (( OW > W )); then
      d=$(( OW - W ))
      PILE=${PILE:d}; S0=${S0:d}; S1=${S1:d}; S2=${S2:d}; S3=${S3:d}
    fi
    for s in "$S0" "$S1" "$S2" "$S3"; do (( ${#s} == W )) || fresh=1; done
  fi
fi
if (( fresh )); then
  LAST=$NOW; MODE=snow; SL_ON=0; SL_X=0; SL_NEXT=$(( NOW + 15 ))
  PILE=$ZEROS; S0=$BLANK; S1=$BLANK; S2=$BLANK; S3=$BLANK
fi
S=( "$S0" "$S1" "$S2" "$S3" )
for ((c = 0; c < W; c++)); do H[c]=${PILE:c:1}; done

# --- advance by the seconds since the last frame (at most 3) --------------
steps=$(( NOW - LAST ))
(( steps < 0 )) && steps=0
(( steps > 3 )) && steps=3
TOTAL=0; for ((c = 0; c < W; c++)); do TOTAL=$(( TOTAL + H[c] )); done
CAP=$(( W * HMAX ))
while (( steps > 0 )); do snow_step; steps=$(( steps - 1 )); done

if (( NOW != LAST || fresh )); then
  PILE=""; for ((c = 0; c < W; c++)); do PILE="$PILE${H[c]}"; done
  printf '%s\n' "x1 $NOW $W $MODE $SL_ON $SL_X $SL_NEXT" "$PILE" \
    "${S[0]}" "${S[1]}" "${S[2]}" "${S[3]}" > "$STATE.$$" && mv -f "$STATE.$$" "$STATE"
fi

# --- compose this frame ---------------------------------------------------
for ((r = NROWS - PILE_ROWS; r < NROWS; r++)); do
  base=$(( (NROWS - 1 - r) * SUB )); row=""
  for ((c = 0; c < W; c++)); do
    lvl=$(( H[c] - base ))
    (( lvl < 0 )) && lvl=0
    (( lvl > SUB )) && lvl=$SUB
    row="$row${RAMP:lvl:1}"
  done
  P[r]=$row
done
PILE_INK=W; [[ $MODE == melt ]] && PILE_INK=B

for r in 0 1 2 3; do OG[r]=$BLANK; OK[r]=$BLANK; done

TX=$(( W - 8 ))            # tree: 7 wide, 1 column from the edge
NX=$(( TX - 8 ))           # Santa: 7 wide, 1 column left of the tree
SX=$(( NX - 9 ))           # snowman: 7 wide, 2 columns left of Santa

VIS=0
for r in 0 1 2 3; do
  x=$(( LW[r] + GAP )); (( x < GX0 )) && x=$GX0
  OFF[r]=$(( x - GX0 )); (( OFF[r] > VIS )) && VIS=${OFF[r]}
done

if (( NX >= VIS )); then
  sg=( "${SANTA_G[@]}" ); sk=( "${SANTA_K[@]}" )
  if (( NOW % 12 < 4 && NOW % 2 )); then
    sg[1]=$WAVE_G1; sk[1]=$WAVE_K1; sg[2]=$WAVE_G2; sk[2]=$WAVE_K2
  fi
  for r in 0 1 2 3; do paint $r $NX "${sg[r]}" "${sk[r]}"; done
fi

if (( SX >= VIS )); then
  fill=$(( TOTAL * 100 / CAP ))
  stage=0
  (( fill >= 10 )) && stage=1
  (( fill >= 30 )) && stage=2
  (( fill >= 50 )) && stage=3
  (( fill >= 70 )) && stage=4
  for ((r = NROWS - stage; r < NROWS; r++)); do paint $r $SX "${SNOW_G[r]}" "${SNOW_K[r]}"; done
fi

for r in 0 1 2 3; do paint $r $TX "${TREE_G[r]}" "${TREE_K[r]}"; done

(( SL_ON )) && paint 0 "$SL_X" "$SL_G" "$SL_K"

# --- print: text, gap, then this row's slice of the scene ------------------
for r in 0 1 2 3; do
  off=${OFF[r]}
  if (( off >= W )); then printf '%s\n' "${ROW[r]}"; continue; fi
  render_row $r $off
  printf -v pad '%*s' $(( GX0 + off - LW[r] )) ''
  printf '%s\n' "${ROW[r]}${pad}${OUT}${RESET}"
done

exit 0
