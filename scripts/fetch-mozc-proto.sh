#!/usr/bin/env bash
#
# fetch-mozc-proto.sh — fetch commands.proto and its transitive dependencies
# from a pinned google/mozc commit, then regenerate Swift types with
# protoc-gen-swift.
#
# Idempotent: rerunning with the same MOZC_SHA produces byte-identical
# output in poc/Sources/YanagiMozcProto/Generated/.
#
# Requires: curl, protoc, protoc-gen-swift (brew install protobuf swift-protobuf)

set -euo pipefail

MOZC_SHA="2b9916deb8204f121a91e6ddad7bf88f0567d706"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
POC_DIR="$(cd "$SCRIPT_DIR/.." && pwd)/poc"

# Scratch directory the raw .proto files land in. Not vendored into git —
# see the "Why not vendor" note in poc/Sources/YanagiMozcProto/README.md.
PROTO_ROOT="$POC_DIR/.mozc-proto"
OUT_DIR="$POC_DIR/Sources/YanagiMozcProto/Generated"

BASE_URL="https://raw.githubusercontent.com/google/mozc/${MOZC_SHA}/src"

# commands.proto's transitive import closure, traced by hand from
# `import` statements in each file. Re-check this list if MOZC_SHA changes
# and protoc starts complaining about missing imports.
PROTO_FILES=(
  "protocol/commands.proto"
  "protocol/candidate_window.proto"
  "protocol/config.proto"
  "protocol/engine_builder.proto"
)

for bin in curl protoc protoc-gen-swift; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo "error: '$bin' not found on PATH. Try: brew install protobuf swift-protobuf" >&2
    exit 1
  fi
done

echo "Fetching Mozc protos @ ${MOZC_SHA} ..."
rm -rf "$PROTO_ROOT"
mkdir -p "$PROTO_ROOT/protocol"

for f in "${PROTO_FILES[@]}"; do
  echo "  $f"
  curl -fsSL "${BASE_URL}/${f}" -o "${PROTO_ROOT}/${f}"
done

echo "Generating Swift into ${OUT_DIR#$POC_DIR/} ..."
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

proto_paths=()
for f in "${PROTO_FILES[@]}"; do
  proto_paths+=("${PROTO_ROOT}/${f}")
done

protoc \
  --proto_path="$PROTO_ROOT" \
  --swift_out="$OUT_DIR" \
  --swift_opt=Visibility=Public \
  "${proto_paths[@]}"

echo "Done. Generated files:"
find "$OUT_DIR" -name '*.pb.swift' | sed "s|$POC_DIR/|  poc/|"
