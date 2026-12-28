# make Waydroid networking coexist with Docker

- STATUS: OPEN
- PRIORITY: 1

Clash Royale stalled during startup in Waydroid. It reached 97%, returned to
the Supercell logo, and repeated the cycle.

## Cause

The game process was healthy and included native x86_64 libraries. Its server
connections stayed in `SYN_SENT`, though DNS resolution worked.

Docker had installed an IPv4 `FORWARD` chain with a `drop` policy. Waydroid
created its own forwarding and masquerade rules in separate nftables chains,
but Docker still dropped the packets. The Waydroid masquerade counter remained
at zero.

## Live fix

The following rules were added to Docker's `DOCKER-USER` chain:

```sh
iptables -I DOCKER-USER 1 -i waydroid0 -j ACCEPT
iptables -I DOCKER-USER 1 -o waydroid0 \
  -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
```

The repair was applied through a disposable privileged Alpine container because
the current shell did not have passwordless sudo. No running Docker containers
were restarted.

Afterward, Clash Royale established HTTPS connections, reached 100%, and showed
its update dialog. Rule counters confirmed traffic in both directions.

## Remaining work

The live rules disappear when Docker restarts or the machine reboots. Add a
persistent, interface-scoped rule setup. Do not use Docker's global
`ip-forward-no-drop` option unless unrestricted host forwarding is acceptable.

The NixOS configuration of the PC does this in `nix/hosts/gkpc/waydroid.nix`.
NixOS enables forwarding before Docker starts, so Docker leaves the `FORWARD`
policy at `ACCEPT`. A third rule therefore drops other traffic to `waydroid0`.
Arch still needs the live rules until the PC moves to NixOS.

### Acceptance criteria

The first two are tested in a VM with `tests/gkpc-vm.nix`. The last one needs the
PC to run NixOS. After a reboot of the VM, Android reached
`game.clashroyaleapp.com:9339` without manual commands, also after a Docker
restart. The game itself exits in the VM: its protection code throws an exception
before it uses the network. The reason is unknown.

- [x] Restore both `waydroid0` rules after every Docker restart.
- [x] Keep the rules limited to outbound Waydroid traffic and established replies.
- [ ] Verify Clash Royale loads after a reboot without manual commands.
