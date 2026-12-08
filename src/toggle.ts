import { walkingpad } from "./walkingpad";

export default async function Command() {
  await walkingpad("toggle");
}
