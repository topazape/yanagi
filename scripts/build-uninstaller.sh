#!/usr/bin/env bash
#
# Build the GUI uninstaller that build-app.sh embeds in Yanagi.app.
# Output: .build-app/Uninstall Yanagi.app.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/.build-app"
OUT_APP="$OUT_DIR/Uninstall Yanagi.app"

mkdir -p "$OUT_DIR"
rm -rf "$OUT_APP"

osacompile -o "$OUT_APP" "$SCRIPT_DIR/uninstaller/Uninstall Yanagi.applescript"
INFO_PLIST="$OUT_APP/Contents/Info.plist"
UNINSTALLER_ID="com.dojou-dev.inputmethod.yanagi.uninstaller"
if /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$INFO_PLIST" >/dev/null 2>&1; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $UNINSTALLER_ID" "$INFO_PLIST"
else
  /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string $UNINSTALLER_ID" "$INFO_PLIST"
fi

# Remove the default asset catalog so macOS uses the bundled applet.icns.
cp "$REPO_ROOT/app/Resources/icons/Uninstall-Yanagi.icns" "$OUT_APP/Contents/Resources/applet.icns"
rm -f "$OUT_APP/Contents/Resources/Assets.car"

# yanagi-tis-disable — a small compiled helper that removes Yanagi's entry
# from AppleEnabledInputSources after removal (#30 follow-up — see
# app/Sources/Yanagi/InputSourceRegistration.swift for why that's the
# mechanism that actually works, not TISDisableInputSource). AppleScript
# can't call CoreFoundation preference APIs directly, so it shells out to
# this instead. Built into Contents/Resources/, which osacompile's app
# template already provides.
swiftc -target arm64-apple-macosx13.0 -O -o "$OUT_APP/Contents/Resources/yanagi-tis-disable" "$SCRIPT_DIR/uninstaller/yanagi-tis-disable.swift"

# The icon and native helper change resources after osacompile signs the bundle.
codesign --force --sign - "$OUT_APP"

echo "Done: $OUT_APP"
