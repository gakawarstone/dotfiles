# make Waydroid networking coexist with Docker

- STATUS: OPEN
- PRIORITY: 1
- BLOCKED BY: the move of the PC to NixOS (PR #107)

On Arch, Docker sets the `FORWARD` policy to `DROP`, which cuts Android off from
the internet. Clash Royale then hangs while loading.

Rules in Docker's `DOCKER-USER` chain fix this. They allow outgoing connections
from `waydroid0` and their replies, and drop everything else sent to it. Docker
adds them on every start:

- On NixOS through `nix/hosts/gkpc/waydroid.nix`, tested in a VM.
- On Arch through `make bootstrap INSTALLERS=waydroid-docker`. This is installed on
  the PC since 2026-12-28, but neither Docker nor the PC has restarted since then.

If the rules are missing, add them by hand:

```sh
sudo iptables -I DOCKER-USER -o waydroid0 \
  -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
sudo iptables -I DOCKER-USER -i waydroid0 -j ACCEPT
```

Start the game from its shortcut in the game list, which opens Waydroid's full UI.
`waydroid app launch` leaves the window black even when the network works.

### Acceptance criteria

On Arch, at the next restart:

- [ ] The rules are back after a reboot or a Docker restart, and Clash Royale loads.

On the PC running NixOS:

- [ ] Clash Royale loads after a reboot without manual commands.
- [ ] Clash Royale connects to its server after `sudo systemctl restart docker`.
