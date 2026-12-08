import { run, toggleBelt } from "./walkingpad";

export default async function Command() {
  await run((padId) => toggleBelt(padId));
}
