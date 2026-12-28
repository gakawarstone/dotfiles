# Enable Secure Boot on gklaptop after the full-disk migration

- STATUS: OPEN

Start a separate PR once the [migration](../../nix/docs/gklaptop-full-disk.md)
is complete and the laptop boots reliably. Leave Secure Boot disabled during
the migration and rollback period.

## Acceptance criteria

- [ ] Evaluate Lanzaboote with the installed NixOS version, LUKS2 and hibernation.
- [ ] Document key enrollment, offline recovery and how to revert firmware changes.
      Keep private signing keys out of Git, the Nix store and the installer ISO.
- [ ] Verify a recovery boot path before enabling enforcement.
- [ ] Verify Secure Boot is active and test cold boot, a rebuild, booting a
      previous signed generation and resuming from hibernation on the laptop.
