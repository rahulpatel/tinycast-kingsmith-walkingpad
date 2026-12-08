import { LaunchProps } from "@raycast/api";
import { parseSpeed, run, setSpeed } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.SetSpeed }>) {
  await run(async (padId) => setSpeed(padId, parseSpeed(props.arguments.speed)));
}
