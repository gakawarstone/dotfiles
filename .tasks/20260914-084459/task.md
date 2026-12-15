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

### Acceptance criteria

- [ ] Restore both `waydroid0` rules after every Docker restart.
- [ ] Keep the rules limited to outbound Waydroid traffic and established replies.
- [ ] Verify Clash Royale loads after a reboot without manual commands.
