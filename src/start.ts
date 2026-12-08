import { LaunchProps } from "@raycast/api";
import { walkingpad } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.Start }>) {
  await walkingpad("start", props.arguments.speed ?? "");
}
