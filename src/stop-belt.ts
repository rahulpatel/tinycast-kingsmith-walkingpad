import { run, stopBelt } from "./walkingpad";

export default async function Command() {
  await run((padId) => stopBelt(padId));
}
