# WalkingPad

Control a KingSmith WalkingPad (A1/P1/R1 family) from Tinycast (or Raycast) over Bluetooth LE.
It's a native Swift binary with no runtime dependencies. Protocol from
[ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).

The pad accepts one Bluetooth connection at a time, so close the phone app first.

## Install on a Mac

The built extension, including the universal binary, is committed in `extension/`, so you don't need to build it.

1. Clone this repo.
2. In Tinycast, go to **Settings → Extensions → Install → Add from folder…** and choose `extension/`.
3. Run **Start/Stop WalkingPad** once, and allow Bluetooth when macOS asks.
4. Optional: give commands global shortcuts in Tinycast.

Commands: Start/Stop (toggle), Start [km/h], Stop, Set Speed <km/h>, Faster [step], Slower [step].

## CLI

`extension/assets/walkingpad` also works on its own:

```
walkingpad toggle | start [kmh] | stop | speed <kmh> | faster [step] | slower [step] | status | scan
```

The pad's Bluetooth ID is cached in `~/.cache/walkingpad-address`. Delete it if you change pads.

## Building

You need the Xcode command-line tools (`swiftc`). Run `./scripts/build.sh`. It rebuilds the
universal binary and the command files in `extension/`. Then re-add the folder in Tinycast.
