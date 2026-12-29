# PS5 PRO

PlayStation launcher with local wake-up before opening Chiaki-ng. The script
discovers the paired PS5, sends a wake command when it reports standby, and waits
up to 35 seconds for it to report ready. If an idle Chiaki instance is open while
the PS5 is in standby, the script closes it before waking so the normal UDP port
is available. It then opens Chiaki, including when local wake fails.

On NixOS, `gkpc` installs Chiaki from nixpkgs, and the launchers use it instead of
the Flatpak. Its settings are in `~/.config/Chiaki`.

On Arch, install as your normal desktop user:

```bash
bash ~/dotfiles/scripts/install_ps5_pro.sh
```

The installer downloads the official x86_64 weekly Flatpak at commit `a9a2805`,
verifies its SHA-256, and installs it for the current user on branch `master`.
This build includes the PSN certificate-chain recovery fix. The system-wide
stable build can remain installed. The weekly build reports version `1.10.0`,
so the version number alone does not identify the patched build.

Required commands are `flatpak`, `curl`, `sha256sum`, and `python3`. Flatpak
installs the required KDE 6.9 runtime, which is now end-of-life. The bundle is
pinned to the build verified on this machine.

To link the script, application entries, and icon without downloading Chiaki:

```bash
bash ~/dotfiles/scripts/install_ps5_pro.sh --configure-only
```

Existing files at those destinations are backed up before linking. This setup
is intended for the PC. On Arch, Home Manager manages these links to files
in `~/dotfiles`, and `scripts/install_ps5_pro.sh` recognizes those links and
can still install Chiaki separately. The desktop
session needs `~/.local/bin` on `PATH` for the application entry.

Search for **PS5 PRO** in the application launcher. Press **Ctrl+Q** in Chiaki
to disconnect and choose whether to put the console into Rest Mode.

Use **PS5 PRO HDMI** when the console is connected to your monitor by HDMI.
The shortcut connects over the local network with video disabled in Chiaki.
Audio and controller input still use Remote Play. Like the game shortcuts,
this shortcut uses the `gws` profile in Chiaki. It copies the profile into a temporary config for the HDMI session.

The Quickshell launch window shows progress as soon as the shortcut runs.
After waking the console, the launcher starts Chiaki and switches the LG
UltraGear `312NTSU0H038` to HDMI 1. Hyprland places the Chiaki window on the
LG's PC output (`DP-1`). On Arch, switching inputs requires `ddcutil` and the
`i2c-dev` kernel module. The launcher uses LG's DDC/CI input command (`F4` at
source address `x50`). If the command fails, Chiaki still starts and the
launch window asks you to select HDMI 1 on the monitor.

On the PC, connecting the paired DualSense (`34:6F:3F:F3:28:99`)
over Bluetooth also opens **PS5 PRO HDMI** while Quickshell is running.
Reloading Quickshell with the controller already connected leaves the console
alone. Reconnecting during an open HDMI session keeps that session active.

Home Manager also installs the PS5 game shortcuts on the PC, with covers pinned
by hash in [`arch-ps5.nix`](../../nix/home/gws/arch-ps5.nix). `make upgrade`
updates them. Launching a game requires `uv`, `secret-tool` and the paired Chiaki
profile. Search for **PS5 Pro Games** to open the Quickshell menu.

An older installer saved the covers as ordinary files, and Home Manager stops at
files it does not own. Move them away once before the first `make upgrade`:

```bash
backup=~/.local/state/dotfiles/backups/ps5-covers
mkdir -p "$backup"
mv -nv ~/.local/share/icons/hicolor/512x512/apps/{gta-vi,fc-27,god-of-war-ragnarok,astros-playroom}-ps5.png "$backup"/
```

Links into `~/dotfiles` can stay. If activation names another file, check it and
move it to the backup as well.

`ps5-pro` accepts only these arguments. `ps5-pro --help` prints them, and an
unknown one is an error that leaves the console alone.

```bash
ps5-pro --check
ps5-pro --hdmi gws
PS5_PRO_HOST=192.168.178.60 ps5-pro
```

The default console address is `192.168.178.60`. Change it in `bins/ps5-pro`,
or set `PS5_PRO_HOST` in the desktop session if the console's address changes.
The launcher follows the operating system's routing preferences. On this
machine Ethernet has metric 100 and Wi-Fi has metric 600.

Pairing keys and PSN tokens stay in the existing user configuration at
`~/.var/app/io.github.streetpea.Chiaki4deck/config/Chiaki/Chiaki.conf`.
The script reads the first registered console's wake key at runtime. On a new
machine, pair the console in Chiaki before testing wake-up. The PS5 must be in
Rest Mode with network access and network wake enabled.

## Remote Play over Ethernet

Check the route and the address used by the active stream.

```bash
ip -4 route get 192.168.178.60
ss -umapn | rg -A 1 'ESTAB.*chiaki'
```

The wired route goes through `eno1` with source `192.168.178.22`. A socket
using `192.168.178.52` is on the Wi-Fi side. On November 21, 2026, NetworkManager
logged an address conflict for Ethernet with the MAC of this PC's own Wi-Fi
adapter, `wlp8s0`. Ethernet still showed as connected but had no IPv4 route to the
PS5. Linux can answer ARP requests for a local IP on another interface when both
interfaces are on the same subnet. [Linux ARP settings](https://docs.kernel.org/networking/ip-sysctl.html#arp-ignore-integer)

The machine has the following persistent settings in
`/etc/sysctl.d/70-local-lan-arp.conf`. They scope ARP replies and announcements
to the relevant interface.

```ini
net.ipv4.conf.eno1.arp_ignore = 1
net.ipv4.conf.eno1.arp_announce = 2
net.ipv4.conf.wlp8s0.arp_ignore = 1
net.ipv4.conf.wlp8s0.arp_announce = 2
```

After applying the file with `sudo sysctl -p /etc/sysctl.d/70-local-lan-arp.conf`,
`nmcli connection up 'Wired connection 1' ifname eno1` restored the wired route.
A reconnect picked up `192.168.178.22` as the local address. A short packet
capture confirmed Remote Play traffic in both directions on `eno1` with Wi-Fi
still connected. Reactivate the connection between streams. The settings were
still active after a reboot on December 28, 2026.

## Bitrate and packet loss

Use `nstat -az UdpRcvbufErrors` for the system-wide receive-buffer error count
and the `d` field in `ss -umapn` for the current socket's drop count. Chiaki
session logs are under
`~/.var/app/io.github.streetpea.Chiaki4deck/data/Chiaki/Chiaki/log/`. Look for
`Clamping reported packet loss`, `FEC failed`, and `Missing reference frame`.
Loss samples cover 200 ms. The crossed-out Wi-Fi icon indicates loss above
the configured threshold and can also appear on Ethernet. [Loss reporting](https://github.com/chiaki-ng/chiaki-ng/blob/a9a2805/lib/src/congestioncontrol.c) · [Stream indicator](https://github.com/chiaki-ng/chiaki-ng/blob/a9a2805/gui/src/qml/StreamView.qml)

- With **100 Mbps requested** on Ethernet, one 1080p session showed 77 socket
  drops and a 53.4% loss spike at 08:03:22. Earlier, on Wi-Fi, the 582 socket
  drops matched 582 system-wide `UdpRcvbufErrors`, evidence of drops at the
  local receive queue.
- With **30 Mbps requested** on the same wired route, the next session had zero
  socket drops when checked several minutes in. A six-second capture averaged
  15.7 Mbps of incoming IP traffic. This is the setting saved in the `gws`
  profile for local PS5 play at 1080p and 30 fps.

Chiaki sends the configured bitrate at session start. The PS5 controls the
actual encode rate. A lower bitrate persisting until reconnect is consistent
with the console adapting after a loss spike. Confirming that requires the
verbose log entries for target and measured bitrate. [Stream negotiation and bitrate logging](https://github.com/chiaki-ng/chiaki-ng/blob/a9a2805/lib/src/streamconnection.c)

Chiaki requests **100 KiB** of `SO_RCVBUF` using the same constant as the
Takion receive window advertised to the console. Linux reports **200 KiB**
because it doubles the requested size to account for overhead. A larger local
buffer could absorb bursts. If the receiver falls behind for longer, queued
packets can add latency. An untested experiment is to request 512 KiB in a
separate build while keeping the advertised Takion window at 100 KiB. The
host's `net.core.rmem_max` is already 7 MiB. [Chiaki socket setup](https://github.com/chiaki-ng/chiaki-ng/blob/a9a2805/lib/src/takion.c#L348) · [Linux socket buffers](https://man7.org/linux/man-pages/man7/socket.7.html)

## 1080p on the LG UltraGear

The LG on `DP-1` runs at 2560×1440. The `gws` profile currently saves
**HQ + Adv Spatial** for native Chiaki rendering. **Ctrl+O** opens the stream
menu, where **HQ + Spatial** is also available as a lighter preset. The preset
can be changed during a stream and is saved with the profile.

## Credits

The PlayStation logo path comes from
[Simple Icons](https://github.com/simple-icons/simple-icons/blob/develop/icons/playstation.svg).
The pinned bundle is available from the
[official weekly release](https://github.com/chiaki-ng/chiaki-ng/releases/tag/weekly-canary-release-a9a2805884cfa83865fdfcc09ca3ddfcd628aa42).
