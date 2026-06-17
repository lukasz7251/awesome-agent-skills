#!/usr/bin/env bash
# grand-council-consensus — runnable, self-verifying multi-LLM gate.
#
# Replaces the "reconstruct the council from memory each time" anti-pattern with a
# single codified runner that (1) liveness-smokes each reviewer BEFORE trusting it,
# (2) enforces a machine-parseable verdict contract, (3) applies an explicit quorum
# policy, and (4) writes an audit trail. A reviewer that runs but produces no valid
# verdict is INVALID — never silently counted as a vote.
#
# Usage:
#   run-council.sh --prompt <base-prompt-file> --out <dir> [--gate merge|standard]
#                  [--timeout 600] [--reviewers codex,grok,agy] [--primary codex]
#
# The --reviewers list is the set of LLM families that are NOT the current driver
# (the driver votes in-session; these are the external CLIs). The --primary (default:
# the first reviewer) must produce a valid verdict for a `merge` gate to CERTIFY.
#
# The base-prompt-file should contain the task framing + the FULL diff to review.
# Per-reviewer FOCUS lines are prepended automatically (attack-surface diversity).
#
# Exit codes: 0 CERTIFY/PASS · 2 REJECT(veto) · 3 INCONCLUSIVE(quorum) · 4 setup error
#
# Verdict contract: each reviewer MUST end with a line of exactly
#   FINAL_VERDICT=CERTIFY        or        FINAL_VERDICT=VETO: <reason>
# Parser takes the LAST such line (dodges a CLI's mid-stream template echo). No such
# line => INVALID (retried once). State is kept in per-reviewer files (bash 3.2-safe,
# and it survives the &-subshell boundary that an in-memory map would not).

set -uo pipefail

TO="$(command -v gtimeout || command -v timeout || true)"
[ -n "$TO" ] || { echo "ERROR: need gtimeout/timeout on PATH (brew install coreutils)" >&2; exit 4; }

# Pinned invocations (drift-proof). NOTE: some CLIs (e.g. agy) read the prompt from
# STDIN, not a positional arg — passing it positionally returns a useless greeting.
run_reviewer() { # $1=name  $2=prompt-file  -> stdout = reviewer output
  case "$1" in
    codex)  "$TO" "$TIMEOUT" codex exec --sandbox read-only \
              -c model_reasoning_effort="high" "$(cat "$2")" </dev/null 2>&1 ;;
    grok)   "$TO" "$TIMEOUT" grok --prompt-file "$2" --reasoning-effort high </dev/null 2>&1 ;;
    agy)    "$TO" "$TIMEOUT" agy --print --model "Gemini 3.1 Pro (High)" \
              --sandbox < "$2" 2>&1 ;;
    claude) "$TO" "$TIMEOUT" claude -p --effort max --model opus "$(cat "$2")" </dev/null 2>&1 ;;
    *) echo "unknown reviewer: $1" >&2; return 4 ;;
  esac
}

smoke_reviewer() { # $1=name -> 0 if the reviewer echoes its liveness token
  local tok="LIVE_OK_$1" sf out; sf="$(mktemp)"
  printf 'Reply with exactly this token and nothing else: %s' "$tok" > "$sf"
  case "$1" in
    codex)  out="$("$TO" 120 codex exec --sandbox read-only "$(cat "$sf")" </dev/null 2>&1)" ;;
    grok)   out="$("$TO" 120 grok --prompt-file "$sf" </dev/null 2>&1)" ;;
    agy)    out="$("$TO" 120 agy --print --model "Gemini 3.1 Pro (High)" < "$sf" 2>&1)" ;;
    claude) out="$("$TO" 120 claude -p --model opus "$(cat "$sf")" </dev/null 2>&1)" ;;
    *) rm -f "$sf"; return 1 ;;
  esac
  rm -f "$sf"; printf '%s' "$out" | grep -q "$tok"
}

# Per-reviewer FOCUS — different attack angles so the council probes the surface,
# not the same spot three times. Generic by default; tailor per project if useful.
focus_for() {
  case "$1" in
    codex)  echo "FOCUS (yours, but report anything): concurrency, async/lifecycle correctness, error handling, resource/handle/token leaks, race conditions." ;;
    grok)   echo "FOCUS (yours, but report anything): fidelity to the intended contract/API/spec, data-layer correctness, boundary/edge cases, test adequacy." ;;
    agy)    echo "FOCUS (yours, but report anything): integration/merge integrity (no silently dropped wiring from a concurrent change), scope hygiene (no unrelated surface touched), docs/i18n parity." ;;
    claude) echo "FOCUS (yours, but report anything): overall design soundness, security, and whether the change actually satisfies the stated acceptance criteria." ;;
    *)      echo "FOCUS: overall correctness and safety to proceed." ;;
  esac
}

# ── args ─────────────────────────────────────────────────────────────────────
BASE_PROMPT=""; OUT=""; GATE="merge"; TIMEOUT=600; REVIEWERS="codex,grok,agy"; PRIMARY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --prompt) BASE_PROMPT="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --gate) GATE="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    --reviewers) REVIEWERS="$2"; shift 2 ;;
    --primary) PRIMARY="$2"; shift 2 ;;
    *) echo "usage: run-council.sh --prompt FILE --out DIR [--gate merge|standard] [--timeout N] [--reviewers a,b,c] [--primary a]" >&2; exit 4 ;;
  esac
done
[ -n "$BASE_PROMPT" ] && [ -f "$BASE_PROMPT" ] || { echo "ERROR: --prompt file required/exists" >&2; exit 4; }
[ -n "$OUT" ] || { echo "ERROR: --out required" >&2; exit 4; }
mkdir -p "$OUT"
IFS=',' read -r -a ALL <<< "$REVIEWERS"
[ -n "$PRIMARY" ] || PRIMARY="${ALL[0]}"   # the merge gate REQUIRES a valid verdict from the primary.
live_of() { cat "$OUT/$1.live" 2>/dev/null || echo dead; }

# ── step 1: liveness smoke (parallel; one wait, no orphan inner &) ───────────
echo "[council] liveness smoke: ${ALL[*]}" >&2
for r in "${ALL[@]}"; do ( smoke_reviewer "$r" && echo live > "$OUT/$r.live" || echo dead > "$OUT/$r.live" ) & done
wait
for r in "${ALL[@]}"; do echo "[council] $r: $(live_of "$r")" >&2; done

# ── build per-reviewer prompts (focus preamble + base) ───────────────────────
for r in "${ALL[@]}"; do
  [ "$(live_of "$r")" = "live" ] || continue
  {
    cat <<EOF
You are ONE reviewer on a heavyweight consensus council gating an AUTOMATED action (no human will
look before it lands). DE-ANCHORING: the author's self-reported test results are a CLAIM, not
evidence — verify independently where you can and judge the diff on its merits. Any GENUINE doubt
about correctness/safety = VETO; cosmetic/style nits are NOT veto material.
$(focus_for "$r")
CONTRACT: the ABSOLUTE LAST line of your output must be EXACTLY one of these two forms, nothing after it:
  FINAL_VERDICT=CERTIFY
  FINAL_VERDICT=VETO: <one-line reason>
Put your specific findings (file:line, why it matters) ABOVE that line.
================================================================================
EOF
    cat "$BASE_PROMPT"
  } > "$OUT/$r.prompt"
done

# ── step 2: real review (parallel, single wait; retry once if no verdict) ────
review_one() { # $1=name
  local attempt
  for attempt in 1 2; do
    run_reviewer "$1" "$OUT/$1.prompt" | sed 's/\x1b\[[0-9;]*m//g' > "$OUT/$1.log"
    grep -qE '^FINAL_VERDICT=(CERTIFY|VETO)' "$OUT/$1.log" && return 0
    echo "[council] $1 produced NO valid verdict on attempt $attempt" >&2
  done
}
echo "[council] reviewing (gate=$GATE, primary=$PRIMARY, timeout=${TIMEOUT}s)…" >&2
for r in "${ALL[@]}"; do [ "$(live_of "$r")" = "live" ] && review_one "$r" & done
wait

# ── step 3: parse verdicts (LAST matching line wins) → per-reviewer files ─────
valid=0; vetoes=0; primary_valid=0
for r in "${ALL[@]}"; do
  if [ "$(live_of "$r")" != "live" ]; then echo DEAD > "$OUT/$r.verdict"; continue; fi
  line="$(grep -E '^FINAL_VERDICT=(CERTIFY|VETO)' "$OUT/$r.log" 2>/dev/null | tail -1)"
  if [ -z "$line" ]; then echo INVALID > "$OUT/$r.verdict"; continue; fi
  case "$line" in
    FINAL_VERDICT=CERTIFY*)
      echo CERTIFY > "$OUT/$r.verdict"; valid=$((valid+1))
      [ "$r" = "$PRIMARY" ] && primary_valid=1 ;;
    *)
      echo VETO > "$OUT/$r.verdict"; echo "${line#FINAL_VERDICT=VETO:}" > "$OUT/$r.reason"
      valid=$((valid+1)); vetoes=$((vetoes+1)); [ "$r" = "$PRIMARY" ] && primary_valid=1 ;;
  esac
done

# ── step 4: decision ─────────────────────────────────────────────────────────
decision="INCONCLUSIVE"; code=3
if [ "$vetoes" -gt 0 ]; then
  decision="REJECT"; code=2
elif [ "$GATE" = "merge" ]; then
  [ "$valid" -ge 2 ] && [ "$primary_valid" -eq 1 ] && { decision="CERTIFY"; code=0; }
else
  [ "$valid" -ge 1 ] && { decision="PASS"; code=0; }
fi

# ── step 5: audit trail ──────────────────────────────────────────────────────
{
  echo "# Grand-council verdict — gate=$GATE — $(date -u +%FT%TZ)"
  echo
  echo "Decision: **$decision**  (valid=$valid, vetoes=$vetoes, primary[$PRIMARY] valid=$primary_valid)"
  echo
  for r in "${ALL[@]}"; do
    echo "## $r — $(cat "$OUT/$r.verdict" 2>/dev/null || echo '?')"
    [ -f "$OUT/$r.reason" ] && echo "_reason:$(cat "$OUT/$r.reason")_"
    echo '```'
    grep -vE '^[[:space:]]*$' "$OUT/$r.log" 2>/dev/null | tail -25
    echo '```'
    echo
  done
} > "$OUT/council-summary.md"

echo "[council] DECISION=$decision (exit $code) — summary: $OUT/council-summary.md" >&2
echo "$decision"
exit "$code"
