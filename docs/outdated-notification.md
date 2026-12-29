# Update notification

Both machines send one desktop notification a day when the installed configuration
is more than a day behind `master`. It names the number of missing commits and days,
the command to update and the latest changes. Nothing updates by itself.

The button "Обновить" opens a terminal with `make -C ~/dotfiles upgrade`. This
command fast-forwards `master` and runs `make switch`. It stops without changing
anything if `~/dotfiles` has uncommitted or untracked files, is on another branch or
has commits that are not on GitHub.

## How it works

- Home Manager writes the commit to `~/.local/share/dotfiles/revision.json`, with
  `dirty` for a build with uncommitted changes. After `make rollback` the file names
  the older commit. Each commit gives a new generation, but rebuilds no packages.
- The user timer `dotfiles-outdated` runs daily at 10:00. If the machine slept or was
  off at that time, it runs on wake-up or login.
- [outdated-notification.py](../nix/home/gws/services/outdated-notification.py) fetches
  `master` into `~/.cache/dotfiles/master.git`, a clone of about 1 MB without file
  contents. It needs no token and does not touch `~/dotfiles`.
- The delay counts from when the oldest missing commit reached `master`. For a pull
  request, this is the time of the merge.
- Without network, GitHub or Quickshell there is no notification. The service writes
  the error to the journal and tries again after a minute, then less often, up to once
  an hour. These errors send no [problem notification](problem-notification.md).
- If the installed commit is not in `master`, for example from a branch, the
  notification says so and gives no number. It waits until `master` has a newer
  commit that is more than a day old. A squash merge also leaves such a commit behind.

If all missing commits change only documentation, tests, CI or the other machine,
there is no notification. The paths are in `dotfiles.outdatedNotification.ignoredPaths`
in [the module](../nix/home/gws/services/outdated-notification.nix),
[arch.nix](../nix/home/gws/profiles/arch.nix) and
[laptop.nix](../nix/home/gws/profiles/laptop.nix). A path missing there only causes
an unnecessary notification.

## Checking it now

```sh
cat ~/.local/share/dotfiles/revision.json
systemctl --user start dotfiles-outdated.service
journalctl --user -u dotfiles-outdated.service
```

To repeat a notification on the same day, first delete
`~/.local/state/dotfiles/outdated-notified`.
