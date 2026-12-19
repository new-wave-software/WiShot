#!/usr/bin/env bash
# Builds WiShot in release mode and wraps it into build/WiShot.app
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
cd "$ROOT"
swift build -c "$CONFIG" --product WiShot
BIN="$(swift build -c "$CONFIG" --show-bin-path)/WiShot"
APP="$ROOT/build/WiShot.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/WiShot"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi
echo "APPL????" > "$APP/Contents/PkgInfo"
if [ -n "${SIGN_ID:-}" ]; then
  # A stable identity, so macOS keeps the Screen Recording grant across rebuilds.
  # Releases are signed by scripts/make-dmg.sh, not here.
  codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
else
  # Ad-hoc sign so macOS remembers the Screen Recording permission between builds.
  codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
fi
echo "Built $APP"
