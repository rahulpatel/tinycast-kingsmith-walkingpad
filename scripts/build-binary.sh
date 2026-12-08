#!/bin/bash
# Rebuilds assets/walkingpad (universal, ad-hoc signed) from swift/walkingpad.swift.
# Commit the result: installs from GitHub use the committed binary and never run this.
set -euo pipefail
cd "$(dirname "$0")/.."
out=swift/build
mkdir -p "$out"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13" swift/walkingpad.swift -o "$out/walkingpad-$arch" \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker swift/Info.plist
done
lipo -create "$out/walkingpad-arm64" "$out/walkingpad-x86_64" -output assets/walkingpad
codesign -s - -f -i dev.rahul.walkingpad assets/walkingpad
rm -rf "$out"
echo "Built assets/walkingpad"
