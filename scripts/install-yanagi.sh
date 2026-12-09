#!/usr/bin/env bash
#
# install-yanagi.sh — one-line installer for people who just want Yanagi
# running, without building from source or fighting Gatekeeper by hand
# (#30 follow-up, replacing the earlier .dmg + "Install Yanagi.app"
# approach — see build-release-zip.sh for why that was abandoned).
#
#   curl -fsSL https://github.com/topazape/yanagi/releases/latest/download/install-yanagi.sh | bash
#
# Downloads the latest release's Yanagi.zip with curl (which — unlike a
# browser — never sets com.apple.quarantine on what it fetches, so the
# ad-hoc-signed, unnotarized Yanagi.app it contains never hits the "is
# damaged, no GUI bypass" Gatekeeper wall a browser download would),
# unzips it, and installs to /Library/Input Methods/ (system-wide,
# matching the old .dmg's target — scripts/install-ime.sh's per-user
# default remains available for anyone building from source instead).
#
# Prefer not to pipe a script straight into a shell without reading it
# first? Entirely reasonable — download it, read it, then run it:
#   curl -fsSLO https://github.com/topazape/yanagi/releases/latest/download/install-yanagi.sh
#   less install-yanagi.sh
#   bash install-yanagi.sh
#
# Asks for your admin password once (via sudo, for the
# /Library/Input Methods/ write) — nothing else needs elevated
# privileges. Safe to rerun to update to a newer release; stops any
# running Yanagi process first so the copy below doesn't fail with
# "resource busy" (same reasoning as uninstall-ime.sh).

set -euo pipefail

REPO="topazape/yanagi"
# Overridable for testing against a pre-release (GitHub's own
# releases/latest/download/ redirect skips anything marked
# "Pre-release", so it 404s until a release is promoted to Latest):
#   YANAGI_ZIP_URL="https://github.com/topazape/yanagi/releases/download/vX.Y.Z/Yanagi.zip" \
#     curl -fsSL .../install-yanagi.sh | bash
ZIP_URL="${YANAGI_ZIP_URL:-https://github.com/$REPO/releases/latest/download/Yanagi.zip}"
DEST_DIR="/Library/Input Methods"
DEST="$DEST_DIR/Yanagi.app"

# Plain-text fallback on non-interactive/no-color terminals, same as
# install-ime.sh.
if [ -t 1 ] && command -v tput >/dev/null 2>&1 && [ "$(tput colors 2>/dev/null || echo 0)" -ge 8 ]; then
  BOLD="$(tput bold)"; GREEN="$(tput setaf 2)"; RESET="$(tput sgr0)"
else
  BOLD=""; GREEN=""; RESET=""
fi
heading() { printf '\n%s%s%s\n' "$BOLD" "$*" "$RESET"; }
done_step() { printf '  %s✓%s %s\n' "$GREEN" "$RESET" "$*"; }

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "Downloading Yanagi from $ZIP_URL ..."
curl -fsSL "$ZIP_URL" -o "$WORK_DIR/Yanagi.zip"

echo "Extracting ..."
ditto -x -k "$WORK_DIR/Yanagi.zip" "$WORK_DIR"

if [ ! -d "$WORK_DIR/Yanagi.app" ]; then
  echo "error: Yanagi.app not found inside Yanagi.zip after extracting — the" >&2
  echo "release asset's shape may have changed; please file an issue." >&2
  exit 1
fi

# Best-effort: stop any already-running instance before overwriting it
# — an orphaned process holding an IMKit/XPC connection can make the
# copy below fail with "resource busy" (same reasoning as
# uninstall-ime.sh).
pkill -f '/Yanagi[.]app/Contents/MacOS/Yanagi([[:space:]]|$)' >/dev/null 2>&1 || true

echo "Installing to $DEST (this needs your admin password — $DEST_DIR is a system folder) ..."
sudo mkdir -p "$DEST_DIR"
sudo rm -rf "$DEST"
sudo cp -R "$WORK_DIR/Yanagi.app" "$DEST"
# Strip extended attributes (harmless here since curl never quarantines
# anything, but rules it out as a variable — same belt-and-suspenders
# move install-ime.sh makes) and bump mtime.
sudo xattr -cr "$DEST"
sudo touch "$DEST"

echo "Launching Yanagi ..."
open "$DEST"

heading "Yanagi.app installed to $DEST"
done_step "Downloaded and installed"
done_step "Launched and registered the Text Input Source"
echo "Set up Mozc Server separately: https://github.com/topazape/mozc-server-macos#readme"
echo "Log out and back in to refresh Input Sources."
echo "After logging back in: System Settings > Keyboard > Input Sources"
echo "should already list \"Yanagi\" under Japanese — no \"+\" needed. Switch"
echo "to it from the menu bar Input menu and try typing \"yanagi\" + Enter in"
echo "TextEdit — expect \"やなぎ\"."
echo
echo "To uninstall later: double-click \"Uninstall Yanagi.app\" in"
echo "/Applications/ (deployed there automatically on Yanagi's first"
echo "launch, i.e. by the \"Launching Yanagi ...\" step just above), or run"
echo "scripts/uninstall-ime.sh from a clone of the repo if you have one."
