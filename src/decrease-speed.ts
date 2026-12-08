import { changeSpeed, run, speedStep } from "./walkingpad";

export default async function Command() {
  await run((padId) => changeSpeed(padId, -speedStep()));
}
