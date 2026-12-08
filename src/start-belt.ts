import { LaunchProps } from "@raycast/api";
import { parseSpeed, run, startBelt } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.StartBelt }>) {
  const { speed } = props.arguments;
  await run((padId) => startBelt(padId, speed?.trim() ? parseSpeed(speed) : undefined));
}
