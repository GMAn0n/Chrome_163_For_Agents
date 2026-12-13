#!/usr/bin/env bash
# Canary 161 strip single-process — measured 405.6 MB median PSS (2026-12-12).
# Newest engine lane; pin the Canary build, never auto-update mid-run.
# Usage: CANARY_BIN=/path/to/chrome-canary ./launch-canary-strip.sh [url]
set -euo pipefail
cd "$(dirname "$0")"; source ./flags.sh
BIN="${CANARY_BIN:-google-chrome-canary}"
CDP="${AI_BROWSER_CDP:-9235}"
PROFILE="${AI_BROWSER_PROFILE:-$(mktemp -d /tmp/ai-browser-profile.XXXXXX)}"
ARGS=(--user-data-dir="$PROFILE" --remote-debugging-port="$CDP"
  --remote-debugging-address=127.0.0.1
  --window-size="${AI_BROWSER_SIZE:-1280,800}" "${AI_BROWSER_FLAGS[@]}")
[ -n "${AI_BROWSER_PROXY:-}" ] && ARGS+=(--proxy-server="$AI_BROWSER_PROXY")
[ "${AI_BROWSER_SINKHOLE:-0}" = 1 ] && ARGS+=(--host-resolver-rules="MAP doubleclick.net 127.0.0.1,MAP googlesyndication.com 127.0.0.1,MAP ads.twitter.com 127.0.0.1")
[ "${AI_BROWSER_NO_SANDBOX:-0}" = 1 ] && ARGS+=(--no-sandbox)
echo "ai-browser canary-strip: bin=$BIN profile=$PROFILE cdp=$CDP"
MALLOC_ARENA_MAX=1 exec nice -n 10 "$BIN" "${ARGS[@]}" "${1:-https://x.com}"
