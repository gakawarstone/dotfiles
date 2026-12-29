# Idle lock

[idle.nix](../nix/home/gws/desktop/idle.nix) generates `hypridle.conf` and starts
hypridle as a user service on both machines.

| Idle time | PC | Laptop |
| --- | --- | --- |
| 10 minutes | Locks the screen | Locks the screen |
| 15 minutes | Turns the monitors off | Turns the monitor off |
| 20 minutes | Nothing | Suspends on battery power. On the charger, waits until it is unplugged |

Normally, any key or mouse movement turns the monitors on. When the
[iPad screen](../configs/sunshine-ipad/README.md) has had focus for 15 minutes,
only returning to a desktop monitor or disabling the iPad screen wakes the desktop.

`Super+Escape` locks the screen
by hand. The screen also locks before suspend on both machines. On the laptop,
only logind handles closing the lid.

`lock` runs swaylock with the colors and image of the current theme from
[configs/swaylock](../configs/swaylock/). On Arch it uses `/usr/bin/swaylock`,
because swaylock from Nix cannot check the password through the PAM of Arch.
If the screen is already locked, `lock` does nothing.

NixOS wraps swaylock, so its process is called `.swaylock-wrapp` there. `lock` and
`idle.nix` look for both names.

## Password attempts on Arch

`make bootstrap` and `make init` allow unlimited password attempts at the lock
screen by default. To apply only this change on an existing installation, run
`sudo bash scripts/install-swaylock-pam.sh` from the repository root.

The [PAM policy](../configs/swaylock/arch.pam) still checks the password.
It skips `pam_faillock`, so swaylock neither counts failed attempts nor enforces
a temporary lockout from another service. Login and sudo keep their usual rules.
The installer only replaces the stock `auth include login` configuration.

## What keeps the screen on

Hyprland counts only the keyboard, mouse, touchpad and touchscreen as activity.
It ignores gamepads. These hold back the lock instead:

- A visible fullscreen window, such as a film or a game.
- A focused game window with a class listed in
  [window_rules.lua](../configs/hyprland/.config/hypr/window_rules.lua).
  Add the class of any other game that you play in a window.
- An open Chiaki window, also when it is in the background.
- `ipad-screen on`, until `ipad-screen off`, even without a connected iPad.
- A program that asks for it, such as a browser that plays a video.

To hold back the lock during any other command, including another Sunshine
instance, run `systemd-inhibit --what=idle <command>`.

If you lock the screen by hand over a film or a game, the monitors still turn
off 15 minutes later.

## Turn it off

```bash
systemctl --user stop hypridle
```

This lasts until the next login. `systemctl --user start hypridle` turns it on
again. `Super+Escape` works without hypridle, but then the screen does not lock
before suspend.

To keep it off, add
`systemd.user.services.hypridle.Install.WantedBy = lib.mkForce [ ];` to the
profile and run `make switch`.

## If swaylock crashes

Hyprland keeps the session locked and shows an error screen. Log in on another
TTY with `Ctrl+Alt+F3` and start the locker again:

```bash
hyprctl --instance 0 eval 'hl.dispatch(hl.dsp.exec_cmd("lock"))'
```
