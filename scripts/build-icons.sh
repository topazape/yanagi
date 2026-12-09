#!/usr/bin/env bash
#
# build-icons.sh — regenerate Yanagi's app icon (Yanagi.icns), mode/menu-bar
# badge (yanagi.tiff), uninstaller icon (Uninstall-Yanagi.icns), and Input
# Sources list glyph (Yanagi-template.pdf) into app/Resources/icons/.
# Also render docs/images/icon.png from the same SVG sources.
#
# Rasterizes via scripts/icons/svg2png.swift / svg2pdf.swift (AppKit's SVG
# decoder — no third-party dependency), then assembles the platform
# formats with the same system tools Apple's own icon pipeline uses:
#   - iconutil -c icns   for the Dock/Finder .icns (from an .iconset dir)
#   - mktiff.swift   for the multi-representation 1x/2x TIFF,
#     matching the format of Apple's own IME mode icons (confirmed against
#     /System/Library/Input Methods/JapaneseIM-RomajiTyping.app's
#     Hiragana.tiff and AinuIM.app's Ainu.tiff).
#   - a single-page PDF for Yanagi-template.pdf, matching AinuIM.app's own
#     Ainu@2x.pdf — see generate.py's template_icon() for why this
#     exists as a separate asset at all.
#
# Only needs to be re-run after editing scripts/icons/generate.py (design
# tweaks) — the output .icns/.tiff are committed like any other resource,
# not regenerated as part of build-app.sh.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ICONS_DIR="$SCRIPT_DIR/icons"
DEST_DIR="$REPO_ROOT/app/Resources/icons"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "Generating SVG sources..."
python3 "$ICONS_DIR/generate.py"

rasterize() {
  swift "$ICONS_DIR/svg2png.swift" "$1" "$2" "$3"
}

echo "Rendering .icns (Dock/Finder)..."
ICONSET="$WORK_DIR/Yanagi.iconset"
mkdir -p "$ICONSET"
# name pt-size px-size pairs per Apple's .iconset naming convention.
declare -a ICONSET_SPECS=(
  "icon_16x16.png:16"
  "icon_16x16@2x.png:32"
  "icon_32x32.png:32"
  "icon_32x32@2x.png:64"
  "icon_128x128.png:128"
  "icon_128x128@2x.png:256"
  "icon_256x256.png:256"
  "icon_256x256@2x.png:512"
  "icon_512x512.png:512"
  "icon_512x512@2x.png:1024"
)
for spec in "${ICONSET_SPECS[@]}"; do
  name="${spec%%:*}"
  px="${spec##*:}"
  rasterize "$ICONS_DIR/src/app-icon.svg" "$ICONSET/$name" "$px"
done
iconutil -c icns "$ICONSET" -o "$WORK_DIR/Yanagi.icns"

echo "Rendering Uninstall-Yanagi.icns..."
UNINSTALLER_ICONSET="$WORK_DIR/Uninstall-Yanagi.iconset"
mkdir -p "$UNINSTALLER_ICONSET"
for spec in "${ICONSET_SPECS[@]}"; do
  name="${spec%%:*}"
  px="${spec##*:}"
  rasterize "$ICONS_DIR/src/uninstaller-icon.svg" "$UNINSTALLER_ICONSET/$name" "$px"
done
iconutil -c icns "$UNINSTALLER_ICONSET" -o "$WORK_DIR/Uninstall-Yanagi.icns"

echo "Rendering yanagi.tiff (menu bar Input menu, 1x + 2x of a 16pt icon)..."
rasterize "$ICONS_DIR/src/badge.svg" "$WORK_DIR/badge-16.tiff" 16
rasterize "$ICONS_DIR/src/badge.svg" "$WORK_DIR/badge-32.tiff" 32
# mktiff.swift, not `tiffutil -cathidpicheck` — the latter concatenates
# the two representations but doesn't tag the 2x one as HiDPI (both end
# up at 72 dpi instead of the 2x rep reading 144 dpi), confirmed against
# AinuIM.app's own Ainu.tiff (#35 follow-up).
swift "$ICONS_DIR/mktiff.swift" "$WORK_DIR/yanagi.tiff" 16 "$WORK_DIR/badge-16.tiff" "$WORK_DIR/badge-32.tiff"

echo "Rendering Yanagi-template.pdf (TISIconLabels > CustomIcon — the glyph System Settings' Input Sources list itself uses, #30 follow-up)..."
swift "$ICONS_DIR/svg2pdf.swift" "$ICONS_DIR/src/template-icon.svg" "$WORK_DIR/Yanagi-template.pdf" 32

echo "Rendering the README icon..."
rasterize "$ICONS_DIR/src/app-icon.svg" "$WORK_DIR/icon.png" 512

mkdir -p "$DEST_DIR"
cp "$WORK_DIR/Yanagi.icns" "$DEST_DIR/Yanagi.icns"
cp "$WORK_DIR/Uninstall-Yanagi.icns" "$DEST_DIR/Uninstall-Yanagi.icns"
cp "$WORK_DIR/yanagi.tiff" "$DEST_DIR/yanagi.tiff"
cp "$WORK_DIR/Yanagi-template.pdf" "$DEST_DIR/Yanagi-template.pdf"
cp "$WORK_DIR/icon.png" "$REPO_ROOT/docs/images/icon.png"

echo "Done:"
echo "  $DEST_DIR/Yanagi.icns"
echo "  $DEST_DIR/Uninstall-Yanagi.icns"
echo "  $DEST_DIR/yanagi.tiff"
echo "  $DEST_DIR/Yanagi-template.pdf"
echo "  $REPO_ROOT/docs/images/icon.png"
