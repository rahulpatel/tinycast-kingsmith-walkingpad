import { LaunchProps } from "@raycast/api";
import { walkingpad } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.Slower }>) {
  await walkingpad("slower", props.arguments.step ?? "");
}
