import { LaunchProps } from "@raycast/api";
import { walkingpad } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.Speed }>) {
  await walkingpad("speed", props.arguments.speed);
}
