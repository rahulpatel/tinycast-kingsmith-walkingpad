#!/bin/bash
# Rebuilds what Tinycast installs: assets/walkingpad (universal, ad-hoc signed) and one
# <command>.js per command. Commit the results; installs never run this.
set -euo pipefail
cd "$(dirname "$0")/.."

# 1. Native binary, with an embedded Info.plist so macOS can ask for Bluetooth access.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13" swift/*.swift -o "$tmp/walkingpad-$arch" \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker swift/Info.plist
done
lipo -create "$tmp/walkingpad-arm64" "$tmp/walkingpad-x86_64" -output assets/walkingpad
codesign -s - -f -i dev.rahulpatel.walkingpad assets/walkingpad

# 2. Command files. Each must be self-contained: Tinycast only copies <command>.js files.
command() { # $1 = command name, $2 = JS expression for the binary's arguments
  ARGS="$2" perl -pe 's/__ARGS__/$ENV{ARGS}/' scripts/command.js > "$1.js"
}
command toggle-belt    '["toggle"]'
command start-belt     '["start", args.speed || ""]'
command stop-belt      '["stop"]'
command set-speed      '["speed", args.speed || ""]'
command increase-speed '["faster", preferences.speedStep || "0.5"]'
command decrease-speed '["slower", preferences.speedStep || "0.5"]'

echo "Built assets/walkingpad and $(ls ./*.js | wc -l | tr -d ' ') command files"
