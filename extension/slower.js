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
    execFile(bin, ["slower", a.step || ""], { timeout: 30000 }, (err, stdout, stderr) =>
      resolve(err ? "⚠️ " + ((stderr || "").trim() || err.message) : stdout.trim())
    )
  );
  await showHUD(message);
};
