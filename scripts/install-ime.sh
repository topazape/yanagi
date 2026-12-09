#!/usr/bin/env bash
#
# install-ime.sh — build Yanagi.app and register it as an Input Method.
#
# Usage: install-ime.sh [debug|release] [--system]
#
#   --system installs to /Library/Input Methods/ (system-wide) instead
#   of the per-user ~/Library/Input Methods/.
#
#   The build itself always runs as the invoking user (not root), even
#   under --system, so `.build`/`.build-app` don't end up root-owned —
#   only the final copy into /Library/Input Methods/ needs elevation,
#   and this script prompts for it via `sudo` itself. Don't run the
#   whole script with `sudo`.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Plain-text fallback on non-interactive/no-color terminals — never the
# only way information is conveyed (numbers/checkmarks carry the meaning
# too), just a bit easier to scan when available.
if [ -t 1 ] && command -v tput >/dev/null 2>&1 && [ "$(tput colors 2>/dev/null || echo 0)" -ge 8 ]; then
  BOLD="$(tput bold)"; DIM="$(tput dim)"; GREEN="$(tput setaf 2)"; RESET="$(tput sgr0)"
else
  BOLD=""; DIM=""; GREEN=""; RESET=""
fi
heading() { printf '\n%s%s%s\n' "$BOLD" "$*" "$RESET"; }
done_step() { printf '  %s✓%s %s\n' "$GREEN" "$RESET" "$*"; }

CONFIGURATION="release"
SYSTEM_WIDE=false
for arg in "$@"; do
  case "$arg" in
    debug|release) CONFIGURATION="$arg" ;;
    --system) SYSTEM_WIDE=true ;;
    *)
      echo "usage: $0 [debug|release] [--system]" >&2
      exit 64
      ;;
  esac
done

"$SCRIPT_DIR/build-app.sh" "$CONFIGURATION"

SRC="$REPO_ROOT/.build-app/Yanagi.app"
if [ "$SYSTEM_WIDE" = true ]; then
  DEST_DIR="/Library/Input Methods"
  OTHER_DIR="$HOME/Library/Input Methods"
  SUDO="sudo"
else
  DEST_DIR="$HOME/Library/Input Methods"
  OTHER_DIR="/Library/Input Methods"
  SUDO=""
fi
DEST="$DEST_DIR/Yanagi.app"

# Installing to both locations at once is the one confirmed way to get a
# pile of duplicate "Hiragana" entries in Input Sources: macOS registers
# each physical Yanagi.app path as its own entry under the same
# TISInputSourceID, and — per the reboot note below — nothing prunes the
# stale one until the input source list is refreshed.
if [ -d "$OTHER_DIR/Yanagi.app" ]; then
  echo "warning: Yanagi.app is also installed at '$OTHER_DIR/Yanagi.app'." >&2
  echo "  Installing to both locations registers duplicate 'Hiragana'" >&2
  echo "  Input Source entries (confirmed after M2). Remove the other" >&2
  echo "  one unless you specifically want both:" >&2
  if [ "$SYSTEM_WIDE" = true ]; then
    echo "    rm -rf \"$OTHER_DIR/Yanagi.app\"" >&2
  else
    echo "    sudo rm -rf \"$OTHER_DIR/Yanagi.app\"" >&2
  fi
  echo >&2
fi

$SUDO mkdir -p "$DEST_DIR"

echo "Installing to $DEST ..."
$SUDO rm -rf "$DEST"
$SUDO cp -R "$SRC" "$DEST"
# Strip extended attributes (harmless, but rules out quarantine/
# provenance metadata as a variable) and bump mtime.
$SUDO xattr -cr "$DEST"
$SUDO touch "$DEST"

heading "Yanagi.app installed to $DEST"
done_step "Built and code-signed"
done_step "Copied into place"

open "$DEST"
echo "Set up Mozc Server separately: https://github.com/topazape/mozc-server-macos#readme"
echo "Log out and back in, then select Yanagi under Japanese in Input Sources."
if [ "$SYSTEM_WIDE" != true ]; then
  echo
  echo "If it still doesn't show up under Japanese after that, retry with"
  echo "  ./scripts/install-ime.sh $CONFIGURATION --system"
  echo "which installs to /Library/Input Methods/ (system-wide) instead —"
  echo "this is where other installed IMEs on this machine actually live."
fi
echo
echo "${DIM}To reinstall after a code change, rerun this script (uninstall +"
echo "reinstall isn't automatic — use scripts/uninstall-ime.sh for a clean"
echo "slate). Log out and back in after changing input source identifiers.${RESET}"

# Best-effort convenience: land the user on the right System Settings
# pane for step 2 above. Not required — silently does nothing if it
# fails (e.g. no GUI session) rather than treating it as an error, since
# the manual steps printed above are the actual source of truth. The
# pane bundle ID is the one System Settings (Ventura's replacement for
# System Preferences, so this holds for LSMinimumSystemVersion 13.0+)
# uses for Keyboard; there's no documented deep link straight to the
# Input Sources edit sheet.
open "x-apple.systempreferences:com.apple.Keyboard-Settings.extension" >/dev/null 2>&1 || true
