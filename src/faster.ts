import { LaunchProps } from "@raycast/api";
import { walkingpad } from "./walkingpad";

export default async function Command(props: LaunchProps<{ arguments: Arguments.Faster }>) {
  await walkingpad("faster", props.arguments.step ?? "");
}
