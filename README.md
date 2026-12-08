# KingSmith WalkingPad for Tinycast

A [Tinycast](https://tinycast.dev) extension that starts and stops a KingSmith WalkingPad treadmill and changes
its speed over Bluetooth. Assign hotkeys to the commands to control the belt from your keyboard.

The extension comes prebuilt: the commands are plain JavaScript and the Bluetooth side is a small native
binary (`assets/walkingpad`), so installing doesn't compile anything.

Tested with the WalkingPad P1. Other models that use the KS Fit app over Bluetooth, such as the A1 and R1,
use the same protocol and should work too. The protocol comes from
[ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).

## Install

In Tinycast, turn on **Settings → Extensions → Enable extensions**, then choose either:

- **Install → Install from GitHub…** and enter `rahulpatel/tinycast-kingsmith-walkingpad`. Tinycast needs
  Node and npm, pnpm, Yarn or Bun for this step, even though there's nothing to build.
- **Install → Add from folder…** with a clone of this repo. This needs nothing else installed.

Then:

1. Switch on the WalkingPad and close the KS Fit app on your phone. The pad only accepts one Bluetooth
   connection at a time.
2. Run **Start or Stop Belt**. macOS asks to allow Tinycast to use Bluetooth. If it doesn't, allow Tinycast
   in System Settings → Privacy & Security → Bluetooth.
3. Optional: give the commands global shortcuts.

## Commands

| Command | What it does |
| --- | --- |
| Start or Stop Belt | Starts the belt if it's stopped, or stops it if it's running |
| Start Belt | Starts the belt, at a speed in km/h if you enter one |
| Stop Belt | Stops the belt |
| Set Speed | Sets the speed between 0.5 and 6.0 km/h, starting the belt if it's stopped |
| Increase Speed / Decrease Speed | Changes the speed by the speed step preference (0.5 km/h by default) |

The first command finds the pad and caches its Bluetooth identifier in `~/.cache/walkingpad-address`.
Delete that file if you switch pads.

## CLI

The binary also works on its own, for example from a terminal or a script:

```
assets/walkingpad toggle | start [kmh] | stop | speed <kmh> | faster [step] | slower [step] | status
```

Set `WALKINGPAD_DEBUG=1` to trace Bluetooth activity on stderr.

## Development

| Path | What it is |
| --- | --- |
| `swift/` | The Bluetooth controller (`Pad.swift`) and its command line (`main.swift`) |
| `scripts/command.js` | Template for every command file |
| `scripts/build.sh` | Rebuilds `assets/walkingpad` and the `<command>.js` files |

After changing anything in `swift/` or `scripts/`, run `./scripts/build.sh` (needs the Xcode command-line
tools) and commit the generated files. Tinycast only installs `package.json`, `<command>.js` files and
`assets/`, and never runs the build script.
