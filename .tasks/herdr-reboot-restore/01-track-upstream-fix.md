# 01: Track the Herdr reboot restore regression

**What to build:** Track the Herdr v0.9.0 shutdown regression until maintainers merge and release a fix that preserves the complete saved session when pane processes exit during an operating-system shutdown.

**Blocked by:** None (can start immediately).

**Status:** ready

- [ ] Confirm whether an upstream follow-up exists for partial workspace loss after the fix released for Herdr issue #3415. If none exists, report the v0.9.0 evidence and link the new report from this task.
- [ ] Record the upstream issue or pull request that covers the partial-loss case, and keep this task open until maintainers merge the fix and publish it in a stable release.
- [ ] Update the single local Herdr installation to the stable release containing the fix.
- [ ] Verify that an operating-system restart restores the same workspace, tab, and pane counts saved before shutdown, with no shrinking `persist.save` events during shutdown.
