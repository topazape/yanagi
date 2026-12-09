#!/usr/bin/env bash
# Preserve the signed app bundle and its resource forks in the release ZIP.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

"$SCRIPT_DIR/build-app.sh" release

APP_BUNDLE="$REPO_ROOT/.build-app/Yanagi.app"
OUT_DIR="$REPO_ROOT/.build-release"
OUT_ZIP="$OUT_DIR/Yanagi.zip"

mkdir -p "$OUT_DIR"
rm -f "$OUT_ZIP"

echo "Zipping $APP_BUNDLE -> $OUT_ZIP ..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$OUT_ZIP"

echo
echo "Done: $OUT_ZIP"
