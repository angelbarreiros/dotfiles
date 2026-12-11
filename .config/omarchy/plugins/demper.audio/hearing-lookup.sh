#!/bin/bash
# Look up how loud a pair of headphones plays a full-scale signal, with Claude
# and web search, for the hearing protection in the audio panel.
#
# Usage: hearing-lookup.sh <device name> [bus]
# Prints one JSON object on stdout:
#   {"ok":true,"sensitivity":106,"reference":"0dBFS","model":"...","source":"https://...","confidence":"high","note":"..."}
#   {"ok":false,"error":"..."}
#
# The device name comes from PipeWire and is passed to Claude as data only, as
# an argument, never through a shell string.

set -uo pipefail

name="${1:-}"
bus="${2:-unknown}"

fail() {
  jq -cn --arg error "$1" '{ok: false, error: $error}'
  exit 0
}

[[ -n $name ]] || fail "no device name"
(( ${#name} <= 120 )) || fail "device name too long"

claude_bin="$(command -v claude 2>/dev/null)"
for candidate in "$HOME/.local/state/omarchy/agent-accounts/bin/claude" "$HOME/.local/bin/claude" "$HOME/.claude/local/claude"; do
  [[ -n $claude_bin ]] && break
  [[ -x $candidate ]] && claude_bin="$candidate"
done
[[ -n $claude_bin ]] || fail "claude CLI not found"

schema='{
  "type": "object",
  "additionalProperties": false,
  "required": ["found", "model", "sensitivity_db", "reference", "source_url", "confidence", "note"],
  "properties": {
    "found": {"type": "boolean"},
    "model": {"type": "string"},
    "sensitivity_db": {"type": "number"},
    "reference": {"type": "string", "enum": ["0dBFS", "1mW", "1Vrms", "other", "unknown"]},
    "source_url": {"type": "string"},
    "confidence": {"type": "string", "enum": ["high", "medium", "low"]},
    "note": {"type": "string"}
  }
}'

prompt="You are looking up a headphone specification for a hearing-protection volume limiter.

The audio output device is named (by the operating system, connected over: ${bus}):
<device>${name}</device>

Identify the exact headphone model and find the sound pressure level it produces at MAXIMUM device volume with a full-scale digital signal, i.e. the spec usually written as \"dB SPL (1 kHz / 0 dBFS)\" for wireless or USB headphones. Search the web; prefer the manufacturer's spec sheet or user manual, then independent lab measurements.

If only a passive sensitivity is published (dB SPL per 1 mW or per 1 Vrms), report that number with reference \"1mW\" or \"1Vrms\" instead. Never convert or guess a number; if nothing reliable is found, set found=false and sensitivity_db=0.
Put the URL of the page the number comes from in source_url, and a short note (one sentence, Spanish) about the source or caveats."

workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
cd "$workdir" || fail "no temp dir"

raw="$(timeout 240 "$claude_bin" -p "$prompt" \
  --output-format json \
  --json-schema "$schema" \
  --allowedTools "WebSearch" "WebFetch" \
  </dev/null 2>/dev/null)" || fail "claude lookup failed or timed out"

result="$(jq -c '.structured_output // (.result | fromjson?) // empty' <<<"$raw" 2>/dev/null)"
[[ -n $result ]] || fail "claude returned no structured answer"

# Validate and bound everything before the panel shows or stores it.
jq -c '
  def clip(n): tostring | gsub("[[:cntrl:]<>]"; "") | .[0:n];
  if (.found != true) then {ok: false, error: ("not found: " + ((.note // "") | clip(200)))}
  elif ((.sensitivity_db | type) != "number" or .sensitivity_db < 80 or .sensitivity_db > 135)
    then {ok: false, error: "implausible sensitivity"}
  else {
    ok: true,
    sensitivity: ((.sensitivity_db * 10 | round) / 10),
    reference: (if (.reference | IN("0dBFS", "1mW", "1Vrms", "other")) then .reference else "unknown" end),
    model: (.model | clip(80)),
    source: (if (.source_url | test("^https://[^\\s\"]{1,300}$")) then .source_url else "" end),
    confidence: (if (.confidence | IN("high", "medium", "low")) then .confidence else "low" end),
    note: (.note | clip(240))
  } end
' <<<"$result" 2>/dev/null || fail "invalid answer"
