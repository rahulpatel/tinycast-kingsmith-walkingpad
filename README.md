# KingSmith WalkingPad for Raycast

A Raycast/Tinycast extension that starts, stops and changes the speed of a KingSmith WalkingPad
(A1/P1/R1 family) over Bluetooth LE. The Bluetooth side is a small native Swift binary
(`assets/walkingpad`), so there's no Python or other runtime to install. Protocol from
[ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).

The pad accepts one Bluetooth connection at a time, so close the phone app first.

## Install

**Tinycast:** go to **Settings → Extensions → Install → Install from GitHub…** and enter `rahulpatel/raycast-kingsmith-walkingpad`.
Tinycast needs Node and npm/pnpm for this; it runs `install --ignore-scripts` and `ray build`.

**Raycast:** run `npm install && npm run dev` in a clone. Raycast keeps the extension after you stop the dev server.

On first use, allow Bluetooth when macOS asks. If it doesn't ask, allow it under
System Settings → Privacy & Security → Bluetooth.

## Commands

| Command | Arguments |
| --- | --- |
| Start/Stop WalkingPad | |
| Start WalkingPad | km/h (optional) |
| Stop WalkingPad | |
| Set WalkingPad Speed | km/h, 0.5–6.0 (starts the belt if needed) |
| WalkingPad Faster / Slower | step (optional, default 0.5) |

## CLI

The binary also works on its own:

```
assets/walkingpad toggle | start [kmh] | stop | speed <kmh> | faster [step] | slower [step] | status | scan
```

The pad's Bluetooth ID is cached in `~/.cache/walkingpad-address`. Delete it if you switch pads.

## Development

- `src/`: the extension's TypeScript. Each command calls the binary and shows its output as a HUD.
- `swift/walkingpad.swift`: the Bluetooth controller. After changing it, run `npm run build:binary`
  (needs Xcode command-line tools) and **commit `assets/walkingpad`**. Installs use the committed
  binary and never compile Swift.
