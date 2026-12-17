#!/bin/bash
#
# antigravity-statusline — Antigravity CLI status line in official Antigravity
# logo colors with a sculpted right-side Antigravity Logo Trophy.
#
# Four rows (identity · ctx · 5h · 7d) in Antigravity Electric Blue / Emerald /
# Sun Yellow / Coral Red / Periwinkle, adapted for Antigravity CLI JSON payloads
# (Orchestrator planner→executor, cycle_mode, gemini/3p quota buckets,
# transcript duration, terminal_width), plus a 15-column half-block Antigravity
# trophy mounted on a stepped gold plinth on the right.
#
# Settings (~/.gemini/antigravity-cli/settings.json):
#   "statusLine": {
#     "type": "command",
#     "command": "~/.gemini/antigravity-cli/antigravity-statusline.sh"
#   }
#
# Env knobs:
#   STATUSLINE_COLOR=truecolor|256   force colour depth (auto-detected otherwise)
#   AGY_TROPHY=0                     rows only, hide the right-side trophy
#   AGY_TROPHY_STATIC=1              disable subtle corner starlight shimmer
#   AGY_MARGIN=N                     columns kept free at the right edge (default 6)
#   AGY_NOW=<epoch>                  testing: pretend it's this second
#   STATUSLINE_DEMO_PCT=0..100       screenshots: fill every gauge to this percent
#   AGY_COST_PREFIX="~"              prefix on estimated non-zero USD (set "" to hide)
#   AGY_STATUSLINE_DUMP=<path>       debug: write raw stdin JSON to this path
#
# Requires: jq. bash 3.2 compatible (stock macOS).

input=$(cat)

if [ -n "${AGY_STATUSLINE_DUMP:-}" ]; then
  printf '%s\n' "$input" > "$AGY_STATUSLINE_DUMP" 2>/dev/null || true
fi

# Byte-oriented locale: keeps ${s:i:1} cheap and lets disp_width() count UTF-8
# bytes itself. Output bytes pass through untouched, and printf '%.2f' / date
# stay locale-neutral.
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

# --- Official Antigravity logo palette ------------------------------------
if [ "$TRUECOLOR" -eq 1 ]; then
  GRAD=(
    "38;2;49;134;255"   # 0: #3186FF Antigravity Electric Blue
    "38;2;43;155;232"   # 1: #2B9BE8 Bright Azure
    "38;2;28;174;186"   # 2: #1CAEBA Electric Teal
    "38;2;0;185;92"     # 3: #00B95C Antigravity Emerald Green
    "38;2;106;204;75"   # 4: #6ACC4B Fresh Lime-Green
    "38;2;220;224;59"   # 5: #DCE03B Bright Yellow-Chartreuse
    "38;2;255;228;50"   # 6: #FFE432 Antigravity Sun Yellow
    "38;2;251;188;4"    # 7: #FBBC04 Antigravity Gold
    "38;2;250;123;56"   # 8: #FA7B38 Antigravity Coral-Orange
    "38;2;252;65;61"    # 9: #FC413D Antigravity Coral Red
  )
  C_ORCH=$'\033[38;2;116;155;255m'   # #749BFF Antigravity Periwinkle
  C_MODEL=$'\033[38;2;74;150;255m'   # #4A96FF Antigravity Electric Blue
  C_DIR=$'\033[38;2;232;241;255m'    # #E8F1FF Antigravity Ice White
  C_GIT=$'\033[38;2;28;208;122m'     # #1CD07A Antigravity Emerald
  C_STAGE=$'\033[38;2;255;210;63m'   # #FFD23F Antigravity Gold
  C_MOD=$'\033[38;2;252;82;78m'      # #FC524E Antigravity Coral Red
  C_MUTE=$'\033[38;2;138;155;184m'   # #8A9BB8 Cool Slate

  FG_PFX="38;2;"
  BG_PFX="48;2;"
  P_YEL="255;228;50"     # #FFE432 Sun Yellow
  P_ORG="251;163;48"     # #FBA330 Apex Orange-Gold
  P_RED="252;65;61"      # #FC413D Coral Red
  P_RED2="252;77;74"     # #FC4D4A Red Shoulder
  P_LGRN="110;209;88"    # #6ED158 Yellow-Green Transition
  P_GRN="0;185;92"       # #00B95C Emerald Green
  P_EMR="24;186;126"     # #18BA7E Emerald-Teal
  P_AQA="78;186;208"     # #4EBAD0 Luminous Aqua Bridge
  P_CYN="42;164;224"     # #2AA4E0 Cyan-Blue Transition
  P_BLU="49;134;255"     # #3186FF Electric Blue
  P_BLU2="58;139;255"    # #3A8BFF Bright Electric Blue
  P_SKY="94;168;255"     # #5EA8FF Sky Blue Flare Highlight
  P_PRW="116;155;255"    # #749BFF Periwinkle
  P_VIO="166;123;224"    # #A67BE0 Red-to-Blue Violet Blend
  P_ROS="223;107;130"    # #DF6B82 Rose-Coral Blend
  P_GLD_HI="255;228;107" # #FFE46B Champagne Gold Highlight
  P_GLD="251;188;4"      # #FBBC04 Trophy Gold
  P_GLD_LO="200;138;30"  # #C88A1E Burnished Gold Base
  P_PLQ_BG="32;38;58"    # #20263A Dark Obsidian-Slate Plaque
  P_ICE="232;241;255"    # #E8F1FF Starlight White
else
  GRAD=(
    "38;5;33"  "38;5;39"  "38;5;43"  "38;5;41"  "38;5;113"
    "38;5;190" "38;5;226" "38;5;214" "38;5;209" "38;5;203"
  )
  C_ORCH=$'\033[38;5;111m'
  C_MODEL=$'\033[38;5;75m'
  C_DIR=$'\033[38;5;255m'
  C_GIT=$'\033[38;5;42m'
  C_STAGE=$'\033[38;5;220m'
  C_MOD=$'\033[38;5;203m'
  C_MUTE=$'\033[38;5;103m'

  FG_PFX="38;5;"
  BG_PFX="48;5;"
  P_YEL="226"; P_ORG="214"; P_RED="203"; P_RED2="203"
  P_LGRN="77"; P_GRN="41"; P_EMR="42"; P_AQA="44"; P_CYN="39"
  P_BLU="33"; P_BLU2="33"; P_SKY="75"; P_PRW="111"; P_VIO="141"; P_ROS="174"
  P_GLD_HI="227"; P_GLD="220"; P_GLD_LO="178"; P_PLQ_BG="236"; P_ICE="255"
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

# One clock read for the whole run (used for pricing cutover, git cache, duration, shimmer).
NOW=$(date +%s)
case "${AGY_NOW:-}" in
  ''|*[!0-9]*) ;;
  *) [ "${#AGY_NOW}" -le 18 ] && NOW=$((10#$AGY_NOW)) ;;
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
  local dir=$1 cache="/tmp/agy-statusline-git-$2" mtime stale=1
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
      MODEL_DISPLAY="${C_ORCH}Orch${RESET} ${C_MODEL}${P_SHORT}${RESET} ${P_EC}${P_EFF}${RESET}${C_MUTE}→${RESET}${E_EC}${E_EFF}${RESET}"
    else
      effort_color "$P_EFF"; P_EC=$EC
      effort_color "$E_EFF"; E_EC=$EC
      MODEL_DISPLAY="${C_ORCH}Orch${RESET} ${C_MODEL}${P_SHORT}${RESET}${P_EFF:+ ${P_EC}${P_EFF}${RESET}}${C_MUTE}→${RESET}${C_MODEL}${E_SHORT}${RESET}${E_EFF:+ ${E_EC}${E_EFF}${RESET}}"
    fi
  elif [ -n "$ORCH_PLANNER" ]; then
    parse_model_parts "$ORCH_PLANNER"
    effort_color "$MP_EFF"
    MODEL_DISPLAY="${C_ORCH}Orch${RESET} ${C_MODEL}${MP_SHORT}${RESET}${MP_EFF:+ ${EC}${MP_EFF}${RESET}}"
  else
    case "$MODEL_NAME" in
      *" ("*")")
        orch_inner=${MODEL_NAME##* (}
        orch_inner=${orch_inner%)}
        MODEL_DISPLAY="${C_ORCH}Orch${RESET} ${C_MODEL}${orch_inner}${RESET}"
        ;;
      *)
        MODEL_DISPLAY="${C_ORCH}Orch${RESET}"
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
  plan)         MODE_DISPLAY="  ${C_ORCH}plan${RESET}" ;;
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
    NORMAL)        vim_tag="${C_STAGE}N${RESET}" ;;
    INSERT)        vim_tag="${C_GIT}I${RESET}" ;;
    VISUAL)        vim_tag="${C_MOD}V${RESET}" ;;
    "VISUAL LINE") vim_tag="${C_MOD}VL${RESET}" ;;
    *)             vim_tag="${C_MUTE}${VIM_MODE}${RESET}" ;;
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
  START_CACHE="/tmp/agy-statusline-start-$SESSION_ID"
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
  estimate_transcript_cost "$TRANSCRIPT_PATH" "$SESSION_ID" "$COST_HINT_MODEL" "agy-statusline" || true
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
# Antigravity Logo Trophy (15 cols x 4 rows)
# ==========================================================================
GAP=3
TROPHY_W=15
MARGIN=${AGY_MARGIN:-6}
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

# Trophy cell builders (zero subshells, always reset to prevent bg bleed)
t_fg()  { T_OUT="${T_OUT}${CSI}${FG_PFX}${1}m${2}${RESET}"; }
t_hb()  { T_OUT="${T_OUT}${CSI}${FG_PFX}${1};${BG_PFX}${2}m▀${RESET}"; }
t_plq() { T_OUT="${T_OUT}${CSI}${FG_PFX}${1};${BG_PFX}${2}m${3}${RESET}"; }

# --- Layout & width check -------------------------------------------------
COLS=${TERM_WIDTH:-}
case $COLS in ''|0|*[!0-9]*) COLS=${COLUMNS:-0} ;; esac
case $COLS in ''|*[!0-9]*) COLS=0 ;; esac

maxw=0
for r in 0 1 2 3; do
  strip_ansi "${ROW[r]}"
  disp_width "$PLAIN"
  LW[r]=$WIDTH
  (( WIDTH > maxw )) && maxw=$WIDTH
done

TROPHY_X=$(( COLS - MARGIN - TROPHY_W ))

if [ "${AGY_TROPHY:-1}" = "0" ] || (( TROPHY_X < maxw + GAP )); then
  for r in 0 1 2 3; do printf '%s\n' "${ROW[r]}"; done
  exit 0
fi

# --- Subtle corner starlight shimmer (calm 2s beat, zero state files) -----
if [ "${AGY_TROPHY_STATIC:-0}" = "1" ]; then
  phase=0
else
  phase=$(( (NOW / 2) % 4 ))
fi

case $phase in
  0) STAR_L_CH="✧"; STAR_L_COL=$P_PRW;    STAR_R_CH="✦"; STAR_R_COL=$P_GLD_HI ;;
  1) STAR_L_CH="✦"; STAR_L_COL=$P_GLD_HI; STAR_R_CH="✧"; STAR_R_COL=$P_ICE    ;;
  2) STAR_L_CH="✧"; STAR_L_COL=$P_ICE;    STAR_R_CH="✦"; STAR_R_COL=$P_GLD    ;;
  *) STAR_L_CH="✦"; STAR_L_COL=$P_GLD;    STAR_R_CH="✧"; STAR_R_COL=$P_PRW    ;;
esac

# --- Build the 4 trophy rows (strictly 15 display columns each) -----------
# Row 0:  ✧   ▄▀▀▀▄   ✦   (Antigravity apex dome: Yellow -> Orange -> Red)
T_OUT=" "
t_fg "$STAR_L_COL" "$STAR_L_CH"
T_OUT="${T_OUT}   "
t_fg "$P_LGRN" "▄"
t_hb "$P_YEL"  "$P_GRN"
t_hb "$P_ORG"  "$P_AQA"
t_hb "$P_RED"  "$P_ROS"
t_fg "$P_RED2" "▄"
T_OUT="${T_OUT}   "
t_fg "$STAR_R_COL" "$STAR_R_CH"
T_OUT="${T_OUT} "
TROPHY_ROW[0]=$T_OUT

# Row 1: (   ▄▀▀▀▀▀▄   )  (mid arch w/ hollow apex ▀, framed by gold cradle)
T_OUT=""
t_fg "$P_GLD_LO" "("
T_OUT="${T_OUT}   "
t_fg "$P_CYN"  "▄"
t_hb "$P_EMR"  "$P_BLU"
t_hb "$P_CYN"  "$P_BLU"
t_fg "$P_BLU"  "▀"
t_hb "$P_PRW"  "$P_BLU2"
t_hb "$P_VIO"  "$P_PRW"
t_fg "$P_PRW"  "▄"
T_OUT="${T_OUT}   "
t_fg "$P_GLD_LO" ")"
TROPHY_ROW[1]=$T_OUT

# Row 2:  ╰ ▄▀▀   ▀▀▄ ╯   (sweeping Electric Blue legs w/ Sky flare tips)
T_OUT=" "
t_fg "$P_GLD"  "╰"
T_OUT="${T_OUT} "
t_fg "$P_SKY"  "▄"
t_hb "$P_BLU2" "$P_BLU"
t_fg "$P_BLU"  "▀"
T_OUT="${T_OUT}   "
t_fg "$P_BLU"  "▀"
t_hb "$P_PRW"  "$P_BLU"
t_fg "$P_SKY"  "▄"
T_OUT="${T_OUT} "
t_fg "$P_GLD"  "╯"
T_OUT="${T_OUT} "
TROPHY_ROW[2]=$T_OUT

# Row 3:  ▄▀ · AGY · ▀▄   (2-tier stepped gold plinth + engraved AGY plaque)
T_OUT=" "
t_fg "$P_GLD_LO" "▄"
t_hb "$P_GLD_HI" "$P_GLD_LO"
t_plq "$P_PRW"    "$P_PLQ_BG" " · "
t_plq "$P_GLD_HI" "$P_PLQ_BG" "AGY"
t_plq "$P_PRW"    "$P_PLQ_BG" " · "
t_hb "$P_GLD_HI" "$P_GLD_LO"
t_fg "$P_GLD_LO" "▄"
T_OUT="${T_OUT} "
TROPHY_ROW[3]=$T_OUT

# --- Print: text, padding, then trophy row --------------------------------
for r in 0 1 2 3; do
  printf -v pad '%*s' $(( TROPHY_X - LW[r] )) ''
  printf '%s%s%s%s\n' "${ROW[r]}" "$pad" "${TROPHY_ROW[r]}" "$RESET"
done

exit 0
