#!/bin/bash
# Build Timewise locally and install it into /Applications.
# Same steps as CI, so a local build cannot diverge from a Release build.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/Timewise.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Timewise" "$APP/Contents/MacOS/Timewise"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --deep --sign - "$APP"
codesign --verify --verbose=2 "$APP"

pkill -x Timewise 2>/dev/null || true
rm -rf "/Applications/Timewise.app"
cp -R "$APP" "/Applications/Timewise.app"
xattr -dr com.apple.quarantine "/Applications/Timewise.app" 2>/dev/null || true

echo "Installed /Applications/Timewise.app"
open -a "/Applications/Timewise.app"
