import { getPreferenceValues, LocalStorage, showHUD } from "@raycast/api";
import { showFailureToast } from "@raycast/utils";
import { changeSpeed, getStatus, setSpeed, startBelt, stopBelt, toggleBelt } from "swift:../swift";

export type PadResult = { id: string; name: string; running: boolean; speedKmh: number };

export { changeSpeed, getStatus, setSpeed, startBelt, stopBelt, toggleBelt };

const PAD_ID_KEY = "padId";

/** Parses a speed typed as an argument, accepting a comma as the decimal separator. */
export function parseSpeed(value: string) {
  const speed = Number(value.trim().replace(",", "."));
  if (!value.trim() || !Number.isFinite(speed) || speed <= 0) {
    throw new Error(`"${value}" isn't a valid speed. Enter a number of km/h, like 3.5.`);
  }
  return speed;
}

export function speedStep() {
  return Number(getPreferenceValues<Preferences>().speedStep ?? "0.5");
}

/** Runs a command against the last pad used (or any nearby pad), remembers which pad answered and shows the result. */
export async function run(action: (padId: string) => Promise<PadResult>) {
  try {
    const padId = (await LocalStorage.getItem<string>(PAD_ID_KEY)) ?? "";
    const result = await action(padId);
    if (result.id) await LocalStorage.setItem(PAD_ID_KEY, result.id);
    await showHUD(message(result));
  } catch (error) {
    await showFailureToast(error, { title: "WalkingPad" });
  }
}

function message({ running, speedKmh }: PadResult) {
  if (!running) return "Belt stopped";
  return speedKmh > 0 ? `Belt at ${speedKmh.toFixed(1)} km/h` : "Belt started";
}
