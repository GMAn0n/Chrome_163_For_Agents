#!/usr/bin/env bash
# Verify chrome163 install: binary, version, strip flags, CDP probe (if display).
set -uo pipefail
PREFIX="${CHROME163_PREFIX:-$HOME/.local/share/chrome163}"
BIN="${CANARY_BIN:-}"
[ -z "$BIN" ] && [ -x "$PREFIX/canary/opt/google/chrome-canary/chrome" ] && BIN="$PREFIX/canary/opt/google/chrome-canary/chrome"
[ -z "$BIN" ] && [ -x "$PREFIX/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary" ] && BIN="$PREFIX/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

check "canary binary executable" '[ -n "$BIN" ] && [ -x "$BIN" ]'
[ -n "$BIN" ] && echo "     $("$BIN" --version 2>/dev/null)"
check "flags.sh present" '[ -f "$PREFIX/flags.sh" ]'
check "strip flags loaded" 'source "$PREFIX/flags.sh" 2>/dev/null && [ "${#AI_BROWSER_FLAGS[@]}" -gt 10 ]'
check "launcher present" '[ -x "$HOME/.local/bin/chrome163" ] || [ -x "$PREFIX/launch-canary-strip.sh" ]'

# Live CDP probe only when a display exists (headed = fingerprint essential).
if [ -n "${DISPLAY:-}" ] && [ -n "$BIN" ]; then
  CDP="${AI_BROWSER_CDP:-9235}"
  PROFILE="$(mktemp -d /tmp/chrome163-verify.XXXXXX)"
  source "$PREFIX/flags.sh"
  MALLOC_ARENA_MAX=1 "$BIN" --user-data-dir="$PROFILE" \
    --remote-debugging-port="$CDP" --remote-debugging-address=127.0.0.1 \
    --window-size=1280,800 "${AI_BROWSER_FLAGS[@]}" \
    ${AI_BROWSER_NO_SANDBOX:+--no-sandbox} about:blank >/dev/null 2>&1 &
  PID=$!
  ok=0
  for _ in $(seq 1 30); do
    if curl -fsS "http://127.0.0.1:$CDP/json/version" >/tmp/chrome163-cdp.json 2>/dev/null; then ok=1; break; fi
    sleep 0.5
  done
  if [ "$ok" = 1 ]; then
    echo "ok   CDP live: $(python3 -c 'import json;print(json.load(open("/tmp/chrome163-cdp.json")).get("Browser",""))' 2>/dev/null)"
  else
    echo "FAIL CDP probe (port $CDP)"; fail=1
  fi
  kill "$PID" 2>/dev/null; sleep 1; kill -9 "$PID" 2>/dev/null
  rm -rf "$PROFILE"
else
  echo "skip CDP probe (no DISPLAY — run chrome163 headed, then see VERIFY.md)"
fi
[ "$fail" = 0 ] && echo "verify: PASS" || echo "verify: FAIL"
exit "$fail"
