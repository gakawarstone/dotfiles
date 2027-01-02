# iPad screen

Hyprland + Sunshine + Moonlight for an iPad Air M2 11-inch over Wi-Fi.
The IPAD output is 2360x1640 at 60 Hz, scale 2, to the right of the two
2560x1440 desktop monitors. Workspace 5 belongs to IPAD.

Run inside the existing Hyprland session, as your normal user:

```bash
bash ~/dotfiles/scripts/install_ipad_screen.sh
```

Sunshine itself comes from Nix, so run `make switch` first. The installer adds
`steam-devices` for access to `/dev/uinput`, then starts the screen.
It asks for sudo only for package installation. Existing configuration files
are preserved on reruns. `--configure-only` prepares user files without sudo.
The existing dotfiles Hyprland directory must be linked to `~/.config/hypr`.

Install [Moonlight Game Streaming](https://apps.apple.com/app/id1000551566)
on the iPad. Allow access to the local network.

1. Open `https://localhost:47990` on the computer. Accept the local self-signed
   certificate and create a Sunshine username and password.
2. In Moonlight, add the computer using the IP printed by `ipad-screen on`.
3. Enter Moonlight's PIN in Sunshine's PIN page.
4. Set Moonlight to Native / Full-screen Landscape, 2360x1640, 60 FPS,
   HEVC, about 25 Mbps, and turn HDR and on-screen gamepad controls off.
5. Open **iPad Desktop**. `Super+5` focuses its workspace;
   `Super+Shift+5` moves the focused window there.

```bash
ipad-screen on
ipad-screen off
ipad-screen status
ipad-screen logs
```

`off` stops only this Sunshine instance, moves the iPad workspaces to HDMI-A-1
(or another physical monitor if absent), then removes the virtual output.
Disconnecting Moonlight alone leaves the virtual screen available until `off`.
The screen is not started automatically after login.
While it is on, the computer does not [lock itself](../../docs/idle-lock.md).
After 15 minutes of continuous focus on IPAD, the desktop monitors turn off,
even during video playback or a Moonlight disconnect. Moving the pointer or
keyboard focus back to either monitor wakes both and resets the timer.
Running `ipad-screen off` also wakes them.

Edit `~/.config/hypr/ipad.lua` to change position or scale, then run `off`/`on`.
Scale 1.25 gives more desktop space; scale 2 gives larger text.
The Sunshine profile, pairing state, and keys live in `~/.config/sunshine-ipad`.
Logs are also available with `journalctl --user -u ipad-screen.service`.

## Touch dock

A dock at the bottom of IPAD replaces the `Super` shortcuts: launcher, terminal,
previous and next window, window width, Page Up, Page Down and close. It acts on
the window last used on the iPad, even when another monitor has the focus. New
windows on workspace 5 take the full width; the width button also offers 50% and
60%. The dock is hidden behind fullscreen windows.

The buttons are in `quickshell/components/IpadDock.qml`, their actions in
`hypr/hosts/ipad-dock.lua`.

## Finger scrolling

Choose the Touchscreen mode in Moonlight. It sends a finger as a mouse, and
`ipad-touch` turns that into real touches on IPAD:

- a swipe scrolls, and the pointer is hidden;
- a tap is a touch;
- a long press is a right click;
- a three-finger tap opens the iPad keyboard.

Moonlight sends only one finger, so pinch to zoom does not work. A finger also no
longer selects text or drags windows. To get the mouse back until the next
`ipad-screen on`, run `systemctl --user stop ipad-touch`.

`ipad-screen on` starts it together with Sunshine. It needs the udev rule
`60-ipad-touch.rules`, which `install_ipad_screen.sh` installs, and it takes over
only the absolute mouse of Sunshine. Logs: `journalctl --user -u ipad-touch`.

On Arch, Home Manager manages `sunshine.conf` and `apps.json` from this
repository. They remain regular files for installer compatibility. Stop the
`ipad-screen` service before applying changed settings. If a file has been
edited outside Home Manager, activation stops so the edits can be reviewed;
pairing state, credentials and logs remain outside Home Manager.

The server uses `capture = wlr`, `encoder = nvenc`, and `output_name = IPAD`.
The web UI accepts only local connections and UPnP is disabled. Both devices
should be on the same LAN, with the iPad on 5/6 GHz Wi-Fi if available.
Other Sunshine instances using the iPad ports must be stopped before `on`.
