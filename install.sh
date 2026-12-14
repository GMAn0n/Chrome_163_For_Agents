#!/usr/bin/env bash
# Agent Browser (formerly Chrome_163_For_Agents) — straight installer.
# Downloads Chrome Canary (Chromium 161 engine, honest UA), applies the
# measured strip config (flags.sh), installs `agent-browser` launcher
# plus `chrome163` compatibility alias, and verifies.
# No sudo. No binaries redistributed — Canary comes from Google directly.
#
# Usage:
#   ./install.sh [--prefix DIR] [--canary-bin PATH] [--no-verify]
#   curl -fsSL https://raw.githubusercontent.com/GMAn0n/Chrome_163_For_Agents/main/install.sh | bash
#
# Env: AGENT_BROWSER_PREFIX / CHROME163_PREFIX (alias), CHROME163_CANARY_BIN
set -euo pipefail

PREFIX="${AGENT_BROWSER_PREFIX:-${CHROME163_PREFIX:-$HOME/.local/share/chrome163}}"
BIN_DIR="$HOME/.local/bin"
CANARY_BIN="${CHROME163_CANARY_BIN:-}"
DO_VERIFY=1
REPO_RAW="https://raw.githubusercontent.com/GMAn0n/Chrome_163_For_Agents/main"

while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) PREFIX="$2"; shift 2 ;;
    --canary-bin) CANARY_BIN="$2"; shift 2 ;;
    --no-verify) DO_VERIFY=0; shift ;;
    -h|--help) grep '^#' "$0" | head -20; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

OS="$(uname -s)"; ARCH="$(uname -m)"
echo "agent-browser install: os=$OS arch=$ARCH prefix=$PREFIX"
mkdir -p "$PREFIX" "$BIN_DIR" "$PREFIX/profile"

# --- 1. Get Canary -----------------------------------------------------------
if [ -n "$CANARY_BIN" ]; then
  [ -x "$CANARY_BIN" ] || { echo "canary-bin not executable: $CANARY_BIN" >&2; exit 1; }
  echo "using existing Canary: $CANARY_BIN"
elif [ -x "$PREFIX/canary/opt/google/chrome-canary/chrome" ]; then
  CANARY_BIN="$PREFIX/canary/opt/google/chrome-canary/chrome"
  echo "Canary already installed: $CANARY_BIN"
elif [ -x "$PREFIX/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary" ]; then
  CANARY_BIN="$PREFIX/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary"
  echo "Canary already installed: $CANARY_BIN"
else
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  case "$OS" in
    Linux)
      [ "$ARCH" = "x86_64" ] || { echo "Linux Canary deb is amd64 only (got $ARCH)" >&2; exit 1; }
      URL="https://dl.google.com/linux/direct/google-chrome-canary_current_amd64.deb"
      echo "downloading Canary: $URL"
      curl -fL --progress-bar -o "$TMP/canary.deb" "$URL"
      mkdir -p "$PREFIX/canary"
      if command -v dpkg-deb >/dev/null 2>&1; then
        dpkg-deb -x "$TMP/canary.deb" "$PREFIX/canary"
      else
        (cd "$TMP" && ar x canary.deb && tar -xf data.tar.* -C "$PREFIX/canary")
      fi
      CANARY_BIN="$PREFIX/canary/opt/google/chrome-canary/chrome"
      ;;
    Darwin)
      URL="https://dl.google.com/chrome/mac/universal/canary/GoogleChromeCanary.dmg"
      echo "downloading Canary: $URL"
      curl -fL --progress-bar -o "$TMP/canary.dmg" "$URL"
      # hdiutil output is tab-separated; the mount path ("/Volumes/Google Chrome
      # Canary 1") contains spaces, so split on tabs, not whitespace.
      MOUNT="$(hdiutil attach -nobrowse -readonly "$TMP/canary.dmg" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')"
      if [ ! -e "$MOUNT/Google Chrome Canary.app" ]; then
        echo "Canary app not found in mounted DMG: $MOUNT" >&2
        hdiutil detach "$MOUNT" >/dev/null || true
        exit 1
      fi
      rm -rf "$PREFIX/Google Chrome Canary.app"
      cp -R "$MOUNT/Google Chrome Canary.app" "$PREFIX/"
      hdiutil detach "$MOUNT" >/dev/null
      xattr -dr com.apple.quarantine "$PREFIX/Google Chrome Canary.app" || true
      CANARY_BIN="$PREFIX/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary"
      ;;
    *) echo "unsupported OS: $OS (Linux/macOS only)" >&2; exit 1 ;;
  esac
fi
[ -x "$CANARY_BIN" ] || { echo "Canary binary missing after install: $CANARY_BIN" >&2; exit 1; }
echo "canary: $("$CANARY_BIN" --version 2>/dev/null || echo unknown)"

# --- 2. Strip config + launcher ---------------------------------------------
# Use local copies when run from a clone; fetch from repo when piped via curl.
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)"
for f in flags.sh launch-canary-strip.sh verify.sh; do
  if [ -f "$SRC_DIR/$f" ]; then
    cp "$SRC_DIR/$f" "$PREFIX/$f"
  else
    curl -fsSL "$REPO_RAW/$f" -o "$PREFIX/$f"
  fi
  chmod +x "$PREFIX/$f"
done

cat > "$BIN_DIR/agent-browser" <<EOF
#!/usr/bin/env bash
# Agent Browser launcher — Canary (Chromium 161) + strip. Usage: agent-browser [url]
export CANARY_BIN="$CANARY_BIN"
export AI_BROWSER_PROFILE="\${AI_BROWSER_PROFILE:-$PREFIX/profile}"
export AI_BROWSER_CDP="\${AI_BROWSER_CDP:-9235}"
exec "$PREFIX/launch-canary-strip.sh" "\${1:-https://x.com}"
EOF
chmod +x "$BIN_DIR/agent-browser"
cp "$BIN_DIR/agent-browser" "$BIN_DIR/chrome163"
chmod +x "$BIN_DIR/chrome163"
echo "launcher: $BIN_DIR/agent-browser (alias: chrome163)"
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    for profile in "$HOME/.zprofile" "$HOME/.bash_profile"; do
      grep -qs '\.local/bin' "$profile" || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$profile"
    done
    echo 'note: added ~/.local/bin to PATH in ~/.zprofile and ~/.bash_profile; open a new terminal or run: export PATH="$HOME/.local/bin:$PATH"'
    ;;
esac

# --- 3. Verify ---------------------------------------------------------------
if [ "$DO_VERIFY" = 1 ]; then
  CANARY_BIN="$CANARY_BIN" CHROME163_PREFIX="$PREFIX" "$PREFIX/verify.sh"
fi
echo "done. Run: agent-browser https://x.com  (alias: chrome163)"
