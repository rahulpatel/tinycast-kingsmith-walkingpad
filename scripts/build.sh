#!/bin/bash
# Builds the universal `walkingpad` binary and the Tinycast/Raycast extension in ./extension.
set -euo pipefail
cd "$(dirname "$0")/.."

ext=extension
mkdir -p build "$ext/assets"

# 1. Universal binary, with an embedded Info.plist so macOS can ask for Bluetooth access.
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13" Sources/walkingpad.swift -o "build/walkingpad-$arch" \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist
done
lipo -create build/walkingpad-arm64 build/walkingpad-x86_64 -output build/walkingpad
rm build/walkingpad-arm64 build/walkingpad-x86_64
codesign -s - -f -i dev.rahul.walkingpad build/walkingpad
cp build/walkingpad "$ext/assets/walkingpad"

# 2. Icon
[ -f "$ext/assets/icon.png" ] || swift scripts/icon.swift "$ext/assets/icon.png"

# 3. Command files: one prebuilt CommonJS file per command, no Node build needed.
command_js() { # $1 = JS expression for the binary's argument list
  cat <<EOF
"use strict";
const { showHUD, environment } = require("@raycast/api");
const { execFile } = require("child_process");
const { chmodSync } = require("fs");
const { join } = require("path");

module.exports.default = async function (props) {
  const a = (props && props.arguments) || {};
  const bin = join(environment.assetsPath, "walkingpad");
  try { chmodSync(bin, 0o755); } catch (e) {}
  const message = await new Promise((resolve) =>
    execFile(bin, $1, { timeout: 30000 }, (err, stdout, stderr) =>
      resolve(err ? "⚠️ " + ((stderr || "").trim() || err.message) : stdout.trim())
    )
  );
  await showHUD(message);
};
EOF
}
command_js '["toggle"]'                       > "$ext/toggle.js"
command_js '["start", a.speed || ""]'         > "$ext/start.js"
command_js '["stop"]'                         > "$ext/stop.js"
command_js '["speed", a.speed]'               > "$ext/speed.js"
command_js '["faster", a.step || ""]'         > "$ext/faster.js"
command_js '["slower", a.step || ""]'         > "$ext/slower.js"

echo "Built $ext/"
