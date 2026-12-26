# Audio devices

WirePlumber names the devices and picks the default ones. Home Manager links the
rules into `~/.config`, so they work with pacman's PipeWire and on NixOS.

| File | Machines | Contents |
| --- | --- | --- |
| [50-bluetooth.conf](../configs/wireplumber/.config/wireplumber/wireplumber.conf.d/50-bluetooth.conf) | all | Name and codec of the WH-CH720N, priority of Bluetooth outputs |
| [50-bluetooth-switch.conf](../configs/pipewire/.config/pipewire/pipewire-pulse.conf.d/50-bluetooth-switch.conf) | all | Switches to Bluetooth headphones on each connection |
| [60-pc-devices.conf](../configs/wireplumber/.config/wireplumber/wireplumber.conf.d/60-pc-devices.conf) | PC | Wave 3 as the microphone, webcam as its fallback, no headset mode, unused devices hidden |

When the PC moves to NixOS, import [pc-audio.nix](../nix/home/gws/desktop/pc-audio.nix)
in its new Home Manager profile.

## Applying changes

Home Manager does not restart the sound services. This interrupts playback:

```sh
systemctl --user restart wireplumber pipewire-pulse
```

## Saved state

WirePlumber keeps choices made by hand in `~/.local/state/wireplumber`. They
stay out of the repository and win over the rules:

- **Volume** is only stored there.
- **Default device.** An output picked in the panel stays until Bluetooth
  headphones connect. When they disconnect, the last picked output that is still
  present returns.
- **Codec.** A saved profile hides the AAC rule. Select AAC once to replace it.
  `wpctl status` shows the device ID and `pw-cli enum-params <id> EnumProfile`
  the index of the AAC profile:

  ```sh
  pw-cli set-param <id> Profile '{ index: <index>, save: true }'
  ```

## Adding or hiding a device

This repository is public. Match by model or with a mask. Node names of Bluetooth
devices contain the MAC address, those of USB devices often the serial number.
To hide a single input or output, set `node.disabled = true` in its rule.

The PC plays only through Bluetooth headphones. Its motherboard jacks and the
monitors are hidden with `device.disabled = true`, so without headphones only
PipeWire's silent "Dummy Output" is left. To use wired headphones or speakers,
remove the first match of that rule and restart WirePlumber.
