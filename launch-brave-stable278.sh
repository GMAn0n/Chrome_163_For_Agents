#!/usr/bin/env bash
# launch-brave-stable278.sh — Brave Nightly 160.1.103.31 strip (Chromium 160), single-process, 80x60 window,
# watchdog-supervised with proactive recycle. Measured ~278 MB PSS static
# (275.6/281.3, 2026-12-12 bench); see
# ~/workspace/goals/x-twitter-skill-for-muse/hidden_files/brave-stable278.md
#
# NAVIGATION RULE (hard): in-page navigation ONLY.
#   - Use Runtime.evaluate: location.href = 'https://x.com/...'
#   - Or SPA nav: click the in-page link / history.pushState + popstate.
#   - NEVER CDP Page.navigate / Page.reload on this config: in soak it
#     killed the single process instantly (3/3); location.href survived.
#     Single-process means a renderer death IS a browser death — there is
#     no tab-crash isolation to fall back on.
#   - Scroll + harvest via Runtime.evaluate (window.scrollTo, DOM reads).
#
# RECYCLE: the supervisor restarts Brave when either
#   - nav count reaches BRAVE278_RECYCLE_NAVS (default 8), or
#   - total PSS of the profile's processes exceeds
#     BRAVE278_RECYCLE_PSS_MB (default 520; nav/load spikes hit ~460 logged-out, a 420 cap thrashes),
# whichever first. Count a nav by `kill -USR1 <supervisor-pid>` or by
# writing the running total to $BRAVE278_STATE_DIR/navs.
# CRASH: unexpected exit is detected immediately (wait) and Brave is
# relaunched; recovery = process start -> CDP /json/version answering,
# logged each time (target <10 s; typically ~2-4 s).
# The same profile dir is reused across recycles/restarts within a run
# (login survives); an auto-created ephemeral profile is deleted on exit.
#
# Env: BRAVE_BIN, BRAVE278_CDP (9245), BRAVE278_DISPLAY (:111),
#   BRAVE278_PROFILE, BRAVE278_SIZE (80,60), BRAVE278_PROXY
#   (http://127.0.0.1:18080), BRAVE278_RECYCLE_NAVS, BRAVE278_RECYCLE_PSS_MB,
#   BRAVE278_MIN_AVAIL_MB (850; first launch waits for it, restarts wait
#   at most 8 s so crash recovery stays <10 s), BRAVE278_STATE_DIR,
#   BRAVE278_MAX_RESTARTS (0 = unlimited)
# Usage: launch-brave-stable278.sh [url]     # foreground supervisor
#        launch-brave-stable278.sh status    # pid/pss/navs/restarts
set -uo pipefail

BIN="${BRAVE_BIN:-$HOME/workspace/browsers/brave-nightly-dl/extracted/opt/brave.com/brave-nightly/brave}"
[ -x "$BIN" ] || BIN="$(command -v brave || true)"
CDP="${BRAVE278_CDP:-9245}"
DISP="${BRAVE278_DISPLAY:-:111}"
SIZE="${BRAVE278_SIZE:-80,60}"
PROXY="${BRAVE278_PROXY:-http://127.0.0.1:18080}"
RECYCLE_NAVS="${BRAVE278_RECYCLE_NAVS:-8}"
RECYCLE_PSS="${BRAVE278_RECYCLE_PSS_MB:-520}"
MIN_AVAIL="${BRAVE278_MIN_AVAIL_MB:-850}"
MAX_RESTARTS="${BRAVE278_MAX_RESTARTS:-0}"
STATE="${BRAVE278_STATE_DIR:-/tmp/brave278-state}"
mkdir -p "$STATE"

pss_mb() { # total PSS (MB) of processes carrying the profile marker
  python3 - "$1" <<'PY'
import os,sys
marker,tot=sys.argv[1],0
for pid in os.listdir("/proc"):
    if not pid.isdigit(): continue
    try:
        if marker not in open(f"/proc/{pid}/cmdline","rb").read().decode(errors="ignore"): continue
        for l in open(f"/proc/{pid}/smaps_rollup"):
            if l.startswith("Pss:"): tot+=int(l.split()[1])
    except Exception: pass
print(round(tot/1024,1))
PY
}
avail_mb() { awk '/MemAvailable/{printf "%d",$2/1024}' /proc/meminfo; }
log() { echo "[brave278 $(date +%H:%M:%S)] $*"; }

if [ "${1:-}" = status ]; then
  echo "supervisor_pid=$(cat "$STATE/supervisor.pid" 2>/dev/null || echo none)"
  echo "brave_pid=$(cat "$STATE/brave.pid" 2>/dev/null || echo none)"
  echo "profile=$(cat "$STATE/profile" 2>/dev/null || echo none)"
  echo "navs=$(cat "$STATE/navs" 2>/dev/null || echo 0) restarts=$(cat "$STATE/restarts" 2>/dev/null || echo 0)"
  P="$(cat "$STATE/profile" 2>/dev/null || true)"
  [ -n "$P" ] && echo "pss_mb=$(pss_mb "$P")"
  curl -s -m 3 "http://127.0.0.1:$CDP/json/version" || echo "cdp=down"; echo
  exit 0
fi

URL="${1:-https://x.com/home}"
EPHEMERAL=0
PROFILE="${BRAVE278_PROFILE:-}"
if [ -z "$PROFILE" ]; then PROFILE="$(mktemp -d /tmp/brave278-profile.XXXXXX)"; EPHEMERAL=1; fi
echo "$$" > "$STATE/supervisor.pid"; echo "$PROFILE" > "$STATE/profile"
echo 0 > "$STATE/navs"; echo 0 > "$STATE/restarts"

# SPKI pin for the egress-proxy CA (secure padlock, no cert-error banner).
CA=/usr/local/share/ca-certificates/hatch-egress-ca.crt
SPKI=""
[ -f "$CA" ] && SPKI="$(openssl x509 -in "$CA" -pubkey -noout 2>/dev/null | openssl pkey -pubin -outform der 2>/dev/null | openssl dgst -sha256 -binary 2>/dev/null | base64)"

FEATS="Translate,MediaRouter,OptimizationHints,BraveRewards,BraveWallet,BraveVPN,BraveNews,BraveTalk,BraveAIChat,BravePlaylist,BraveSearch,BraveShields,BraveSpeedReader,InterestFeedV2,LiveCaption,OnDeviceSpeechRecognition,WebOTP,MediaSessionService,AutofillServerCommunication,CalculateNativeWinOcclusion,Prerender2,BackForwardCache"
ARGS=(
  --remote-debugging-port="$CDP" --remote-debugging-address=127.0.0.1
  --user-data-dir="$PROFILE" --window-size="$SIZE" --window-position=0,0
  --proxy-server="$PROXY" --disable-blink-features=AutomationControlled
  --lang=en-US --no-sandbox --disable-dev-shm-usage --no-first-run
  --no-default-browser-check --mute-audio --hide-crash-restore-bubble
  --use-gl=angle --use-angle=swiftshader
  --disable-background-networking --disable-sync --disable-translate
  --disable-extensions
  --disable-features="$FEATS"
  --disable-component-update --disable-domain-reliability
  --disable-client-side-phishing-detection --disable-speech-api
  --disable-print-preview --disable-default-apps
  --disable-breakpad --disable-crash-reporter
  --disable-gpu-shader-disk-cache --disable-application-cache
  --renderer-process-limit=1 --process-per-site --num-raster-threads=1
  --disable-threaded-compositing --disable-threaded-animation
  --disk-cache-size=1048576 --media-cache-size=1048576
  --host-resolver-rules="MAP doubleclick.net 127.0.0.1,MAP googlesyndication.com 127.0.0.1,MAP ads.twitter.com 127.0.0.1"
  --js-flags="--max-old-space-size=128 --max-semi-space-size=1 --initial-old-space-size=8 --optimize-for-size --no-concurrent-marking --no-concurrent-sweeping"
  --single-process --no-zygote
)
[ -n "$SPKI" ] && ARGS+=(--ignore-certificate-errors-spki-list="$SPKI")

# Own Xvfb (1280x800 screen so screen.* fingerprint stays normal; the
# 80x60 is the window). Never touch another display/runner.
XVFB_PID=""
if ! xdpyinfo -display "$DISP" >/dev/null 2>&1; then
  Xvfb "$DISP" -screen 0 1280x800x24 >/dev/null 2>&1 &
  XVFB_PID=$!; sleep 2
fi

BRAVE_PID=""; NAVS=0; RESTARTS=0; STOP=0; LAUNCH_T=0; PSS_OVER=0
trap 'NAVS=$((NAVS+1)); echo "$NAVS" > "$STATE/navs"' USR1
trap 'STOP=1' INT TERM

launch() { # $1 = first|restart ; echoes recovery seconds via $RECOVERY
  [ "$STOP" = 1 ] && { RECOVERY="?"; return 0; }
  local waited=0 limit=180
  [ "$1" = restart ] && limit=8
  while [ "$(avail_mb)" -le "$MIN_AVAIL" ] && [ "$waited" -lt "$limit" ]; do
    log "avail $(avail_mb)MB <= ${MIN_AVAIL}MB, waiting"; sleep 2; waited=$((waited+2))
  done
  local t0; t0=$(date +%s.%N)
  DISPLAY="$DISP" TZ=America/New_York LANG=en_US.UTF-8 MALLOC_ARENA_MAX=1 \
    nice -n 19 "$BIN" "${ARGS[@]}" "$URL" >>"$STATE/brave.log" 2>&1 &
  BRAVE_PID=$!; echo "$BRAVE_PID" > "$STATE/brave.pid"
  RECOVERY="?"
  for _ in $(seq 1 60); do
    if curl -s -m 2 "http://127.0.0.1:$CDP/json/version" >/dev/null 2>&1; then
      RECOVERY=$(python3 -c "print(round($(date +%s.%N)-$t0,2))"); break
    fi
    alive || break
    sleep 0.25
  done
  LAUNCH_T=$(date +%s); PSS_OVER=0
  log "launched pid=$BRAVE_PID cdp=$CDP display=$DISP size=$SIZE profile=$PROFILE recovery=${RECOVERY}s avail=$(avail_mb)MB"
}

alive() { # zombie-aware: kill -0 succeeds on unreaped children
  [ -n "$BRAVE_PID" ] || return 1
  local st; st="$(awk '{print $3}' /proc/"$BRAVE_PID"/stat 2>/dev/null)" || return 1
  [ -n "$st" ] && [ "$st" != Z ]
}
stop_brave() {
  alive || return 0
  kill -TERM "$BRAVE_PID" 2>/dev/null
  for _ in $(seq 1 12); do alive || return 0; sleep 0.25; done
  kill -KILL "$BRAVE_PID" 2>/dev/null
}

launch first
while [ "$STOP" = 0 ]; do
  # Poll: crash (pid gone), nav budget, PSS budget.
  sleep 1
  [ "$STOP" = 1 ] && break
  # Driver may also write the nav total directly.
  FILE_NAVS="$(cat "$STATE/navs" 2>/dev/null || echo 0)"
  [ "$FILE_NAVS" -gt "$NAVS" ] 2>/dev/null && NAVS="$FILE_NAVS"
  if ! alive; then
    wait "$BRAVE_PID" 2>/dev/null; RC=$?
    RESTARTS=$((RESTARTS+1)); echo "$RESTARTS" > "$STATE/restarts"
    log "CRASH/EXIT rc=$RC restarts=$RESTARTS — restarting now"
    [ "$MAX_RESTARTS" -gt 0 ] && [ "$RESTARTS" -gt "$MAX_RESTARTS" ] && { log "max restarts hit"; break; }
    NAVS=0; echo 0 > "$STATE/navs"
    launch restart
    log "crash recovery=${RECOVERY}s (target <10s)"
    continue
  fi
  PSS="$(pss_mb "$PROFILE")"
  # PSS spikes during nav/load: require 2 consecutive over-threshold polls
  # and a 20 s post-launch grace before PSS alone can trigger a recycle.
  if python3 -c "exit(0 if $PSS>$RECYCLE_PSS else 1)"; then PSS_OVER=$((PSS_OVER+1)); else PSS_OVER=0; fi
  PSS_TRIP=0
  [ "$PSS_OVER" -ge 2 ] && [ $(( $(date +%s) - LAUNCH_T )) -ge 20 ] && PSS_TRIP=1
  if [ "$NAVS" -ge "$RECYCLE_NAVS" ] || [ "$PSS_TRIP" = 1 ]; then
    RESTARTS=$((RESTARTS+1)); echo "$RESTARTS" > "$STATE/restarts"
    log "RECYCLE navs=$NAVS/$RECYCLE_NAVS pss=${PSS}MB/${RECYCLE_PSS}MB restarts=$RESTARTS"
    stop_brave; NAVS=0; echo 0 > "$STATE/navs"
    launch restart
    log "recycle recovery=${RECOVERY}s"
  fi
done

log "supervisor stopping"
stop_brave
[ -n "$XVFB_PID" ] && kill "$XVFB_PID" 2>/dev/null
[ "$EPHEMERAL" = 1 ] && rm -rf "$PROFILE"
exit 0
