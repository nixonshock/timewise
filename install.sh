#!/bin/bash
# Build MacTime locally and install it into /Applications.
# Same steps as CI, so a local build cannot diverge from a Release build.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/MacTime.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MacTime" "$APP/Contents/MacOS/MacTime"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --deep --sign - "$APP"
codesign --verify --verbose=2 "$APP"

pkill -x MacTime 2>/dev/null || true
rm -rf "/Applications/MacTime.app"
cp -R "$APP" "/Applications/MacTime.app"
xattr -dr com.apple.quarantine "/Applications/MacTime.app" 2>/dev/null || true

echo "Installed /Applications/MacTime.app"
open -a "/Applications/MacTime.app"
