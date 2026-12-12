#!/usr/bin/env bash
#
# uninstall-ime.sh — remove Yanagi.app and its input source registration.
#
# Usage: uninstall-ime.sh [--system | --all]
#
#   (no flags)  removes ~/Library/Input Methods/Yanagi.app — the
#               install-ime.sh default.
#   --system    removes /Library/Input Methods/Yanagi.app instead (sudo).
#   --all       removes from both locations.
#
# Also clears Yanagi's entry from AppleEnabledInputSources (the
# com.apple.HIToolbox preference System Settings' Input Sources list
# actually renders from — see issue #33 and
# app/Sources/Yanagi/InputSourceRegistration.swift for the full story),
# via the same scripts/uninstaller/yanagi-tis-disable.swift helper the GUI
# "Uninstall Yanagi.app" uses. Only ever touches entries whose "Bundle ID"
# matches com.dojou-dev.inputmethod.yanagi exactly — never rewrites the array
# wholesale, so other IMEs' entries are untouched.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TARGET="user"
for arg in "$@"; do
  case "$arg" in
    --system) TARGET="system" ;;
    --all) TARGET="all" ;;
    *)
      echo "usage: $0 [--system | --all]" >&2
      exit 64
      ;;
  esac
done

USER_DIR="$HOME/Library/Input Methods"
SYSTEM_DIR="/Library/Input Methods"

# Best-effort: stop the running Yanagi host process before removing its
# bundle. `rm -rf` on a running app's directory doesn't error on macOS
# (unlike Windows) — it just unlinks the directory entries and the
# process keeps running off the now-deleted inode — but that orphaned
# process can still hold an active IMKit/XPC connection to
# imklaunchagent, which is enough to make a later Finder drag-and-drop
# of a new Yanagi.app into the same path fail with "The operation can't
# be completed because the item is in use." Matches what the GUI
# "Uninstall Yanagi.app" (scripts/uninstaller/Uninstall Yanagi.applescript) already
# does. A no-op, not an error, if Yanagi wasn't running.
echo "Stopping Yanagi (if running) ..."
pkill -f '/Yanagi[.]app/Contents/MacOS/Yanagi([[:space:]]|$)' >/dev/null 2>&1 || true

remove_bundle() {
  local dir="$1" sudo_prefix="$2"
  local bundle="$dir/Yanagi.app"
  if [ -d "$bundle" ]; then
    echo "Removing $bundle ..."
    $sudo_prefix rm -rf "$bundle"
  else
    echo "Not installed at $bundle — nothing to remove there."
  fi
}

case "$TARGET" in
  user) remove_bundle "$USER_DIR" "" ;;
  system) remove_bundle "$SYSTEM_DIR" "sudo" ;;
  all)
    remove_bundle "$USER_DIR" ""
    remove_bundle "$SYSTEM_DIR" "sudo"
    ;;
esac

# Reset the one-shot "log out and back in" prompt (FirstRunPrompt.swift)
# so a later reinstall shows it again instead of staying permanently
# silent. It's keyed off a plain `UserDefaults` flag, deliberately
# independent of any registration state that survives this uninstall
# (see that file's doc comment) — which also means, without this,
# nothing else would ever clear it: `~/Library/Preferences/` isn't
# touched by removing the app bundle above (#32 follow-up, found the
# same way #32 itself was — a stale flag surviving an uninstall).
echo "Resetting the first-run \"log out\" prompt ..."
defaults delete com.dojou-dev.inputmethod.yanagi FirstRunLogoutPromptShown >/dev/null 2>&1 || true

# Best-effort: clear the Input Sources entry too, same as the GUI
# uninstaller. Compiled on the fly rather than checked in as a binary —
# not fatal if swiftc isn't available (e.g. Xcode Command Line Tools
# missing), the entry just lingers as a stale, non-switchable-to row
# until manually cleared or a reboot, same as before this existed.
echo "Clearing Yanagi's Input Sources entry (if any) ..."
HELPER_DIR="$(mktemp -d "${TMPDIR:-/tmp}/yanagi-tis-disable.XXXXXXXX")"
trap 'rm -rf "$HELPER_DIR"' EXIT
DISABLE_HELPER="$HELPER_DIR/yanagi-tis-disable"
if swiftc -O -o "$DISABLE_HELPER" "$SCRIPT_DIR/uninstaller/yanagi-tis-disable.swift" 2>/dev/null; then
  "$DISABLE_HELPER" || true
else
  echo "  (skipped — swiftc unavailable; 'Hiragana (Yanagi)' may linger in" >&2
  echo "  System Settings > Keyboard > Input Sources, non-switchable-to." >&2
  echo "  Clear it by hand there with '−', no reboot needed.)" >&2
fi

echo
echo "Done. The conversion service and its data remain installed."
