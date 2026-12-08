# KingSmith WalkingPad

Control a KingSmith WalkingPad treadmill from Raycast over Bluetooth. Start and stop the belt, set an exact speed, or speed it up and slow it down. Assign hotkeys to the commands to control the belt without leaving your keyboard. Everything runs inside the extension, so there's nothing else to install.

Tested with the WalkingPad P1. Other models that use the KS Fit app over Bluetooth, such as the A1 and R1, use the same protocol and should work too.

## Setup

1. Switch on the WalkingPad.
2. Close the KS Fit app on your phone. The WalkingPad only accepts one Bluetooth connection at a time.
3. Run any command. The extension finds the WalkingPad and remembers it.

The first time you use the extension, macOS asks for permission to use Bluetooth.

## Commands

- **Start or Stop Belt** starts the belt if it's stopped, or stops it if it's running.
- **Start Belt** starts the belt, at a speed in km/h if you enter one.
- **Stop Belt** stops the belt.
- **Set Speed** sets the speed between 0.5 and 6.0 km/h, starting the belt if it's stopped.
- **Increase Speed** and **Decrease Speed** change the speed by the speed step in the preferences (0.5 km/h by default).

## Troubleshooting

- **"No WalkingPad found":** make sure the WalkingPad is switched on and isn't connected to the KS Fit app on your phone.
- **Raycast can't use Bluetooth:** allow Raycast in System Settings → Privacy & Security → Bluetooth.

The Bluetooth protocol comes from [ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).
