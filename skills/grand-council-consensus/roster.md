# Council roster + per-member invocation

## Family detection (one per family, ≥3, no vendor double-veto)

Probe PATH; map each CLI to a vendor family; take the **strongest** model per family. **Whichever family
is running the current session is the in-session driver-member** (full vote + veto) — don't also spawn an
external CLI of that same family for the council (no vendor double-veto). **Exclude `gemini`** when `agy`
is present (deprecated Google duplicate — `agy` is the Google voice).

| Family | CLI | Council member |
|---|---|---|
| Anthropic | `claude` | driver **if** the session runs in Claude Code; else external |
| OpenAI | `codex` | driver **if** the session runs in Codex; else external |
| xAI | `grok` | driver **if** the session runs in grok; else external |
| Google | `agy` | driver **if** the session runs in agy; else external (NOT `gemini`) |

So: exactly **one** family is the in-session driver; the **other three** are invoked as external CLIs.

**Quorum:** ≥3 distinct families (driver + ≥2 externals). `<3` ⇒ **do not convene** → fall back to a single
peer reviewer or the human. Never call a "council" a council with one vendor twice.

## Per-member calls (max reasoning + web search, `gtimeout 600`, `</dev/null`)

```bash
TO=$(command -v gtimeout || command -v timeout)

# codex (OpenAI) — NB: --search is a GLOBAL flag, BEFORE `exec`. Web grounding is BEST-EFFORT
# (may be removed/deprecated on the installed build — probe `codex features list`).
"$TO" 600 codex --search exec --sandbox read-only -c model_reasoning_effort="high" "$PROMPT" </dev/null

# grok (xAI) — web search is DEFAULT-ON; do NOT pass --disable-web-search.
"$TO" 600 grok --prompt-file "$PROMPT_FILE" --reasoning-effort high </dev/null

# agy (Google) — strongest Google model from `agy models` (e.g. "Gemini 3.1 Pro (High)").
# Reads the prompt from STDIN, not a positional arg. Its --print-timeout default is 5m; raise it
# under the 600s cap. Web search: verify tool/flag at runtime.
"$TO" 600 agy --print --model "Gemini 3.1 Pro (High)" --sandbox --print-timeout 9m < "$PROMPT_FILE"

# claude (Anthropic) — only when the driver is NOT claude (i.e. some other driver convenes the council).
"$TO" 600 claude -p --effort max --model opus --tools <…WebSearch…> "$PROMPT" </dev/null
```

> The exact model names / flags drift between CLI releases. Treat the lines above as the pinned starting
> point and verify against the installed build (`codex --help`, `grok --help`, `agy models`, `claude --help`).
> The two invariants that do NOT drift: **strongest model + max reasoning**, and **never let a CLI hang on
> stdin** (`</dev/null`, or feed the prompt file on stdin for the CLIs that read it from there, like `agy`).

## Web-search reliability

- **Reliable:** `grok` (default-on), `claude` (real-time citation-bearing WebSearch tool).
- **Best-effort:** `codex` (web search may be removed/deprecated — `codex features list`), `agy` (verify
  its web tool at runtime). If a member's web grounding is unavailable, note it in the minutes; the
  reliable members carry the search bar.

## Hard rules for every call

- **`</dev/null`** on stdin (prevents the CLI hanging "Reading additional input from stdin…" until the cap),
  or feed the prompt on stdin for the CLIs that read it from there (`agy`).
- **Mandatory `gtimeout`/`timeout` wrapper** — a tool-level timeout is NOT a real cap (some harnesses may
  auto-background and ignore it). 600s per call (web + max reasoning is slow; the >5-min prompt-cache miss
  is an accepted heavy-tier cost).
- **Strongest model + max effort** per member — never downgrade "because it's a review".
- On a reviewer error/timeout: one retry, then drop that member for the round — but **re-check quorum**
  (if dropping it leaves <3 families, the council can't conclude → human).
