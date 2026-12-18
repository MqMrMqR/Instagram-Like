#!/bin/sh
# Run the local model and map checks on a Mac with Xcode installed.
set -eu
cd "$(dirname "$0")/.."
temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/instagram-like.XXXXXX")
trap 'rm -rf "$temp_dir"' EXIT
xcrun swiftc -parse-as-library -O \
    InstagramLike/Models/InboxNote.swift \
    InstagramLike/Models/OfflineAtlas.swift \
    InstagramLike/Models/ImageCropGeometry.swift \
    Tests/OfflineTests.swift -o "$temp_dir/offline-tests"
"$temp_dir/offline-tests" "$PWD/InstagramLike/Media"
