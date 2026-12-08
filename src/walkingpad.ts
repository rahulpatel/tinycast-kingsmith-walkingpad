import { environment, showHUD } from "@raycast/api";
import { execFile } from "node:child_process";
import { chmodSync } from "node:fs";
import { join } from "node:path";

/** Runs the bundled native `walkingpad` binary and shows its output as a HUD. */
export async function walkingpad(...args: string[]) {
  const bin = join(environment.assetsPath, "walkingpad");
  try {
    chmodSync(bin, 0o755); // downloads don't always keep the executable bit
  } catch {
    // read-only install; the bit is probably already set
  }
  const message = await new Promise<string>((resolve) =>
    execFile(bin, args, { timeout: 30_000 }, (error, stdout, stderr) =>
      resolve(error ? `⚠️ ${stderr.trim() || error.message}` : stdout.trim()),
    ),
  );
  await showHUD(message);
}
