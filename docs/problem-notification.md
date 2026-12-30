# Problem notifications

Both machines send a desktop notification when a service fails, a disk gets worse
or a filesystem has less than 10 % free space. The same problem appears at most
once a day.

| Problem | When it is checked | Notification |
| --- | --- | --- |
| Failed service or timer | Immediately | Name and reason. A click opens its journal |
| Disks | Daily | Only what is new or worse since the last check |
| Free space | Hourly | Daily while less than 10 % is free |

## Services

[problem-notification.nix](../nix/home/gws/services/problem-notification.nix) adds
`OnFailure` to every user service and timer from Home Manager, so new ones are
included. `dotfiles-failure@` itself is the only exception.

- A service with `Restart=` reports its first crash, even if the restart works.
  `RestartMode=direct` turns this off. `dotfiles-outdated` uses it, because it
  only retries while the machine is offline. Its other errors are in the journal.
  `worktree-cleanup` uses it too, and reports a failure only after its last
  attempt, about an hour after the first.
- Stopping a service is no failure, even if the program then exits with an error.
- System services, for example `eduroam-profile` on the laptop, are not covered.

## Disks

The values come from UDisks2, without root, `smartctl` or a self-test. UDisks2
reads the disks every ten minutes. If its values are older than an hour, the check
waits for new ones. Without UDisks2, only the disks are skipped.

| Value | Notification |
| --- | --- |
| Wear | At 80, 90 and 100 % of the rated endurance |
| Spare cells (NVMe) | Below 50 %, and at the limit of the manufacturer |
| Temperature | NVMe: the limit of the disk, otherwise 80 °C. SATA: 70 °C for an SSD, 60 °C for a hard disk |
| Read and write errors, bad sectors, minutes of overheating | Each increase |
| Warnings from the disk itself | Each new one |
| Unsafe shutdowns | Never, an increase is only in the journal. It means a power cut or a reset, not a broken disk |

A disk that stays broken sends one notification, and another one if it gets worse.
To silence a disk completely, add its model from `lsblk -o MODEL`:

```nix
dotfiles.problemNotification.ignoredDisks = [ "WALRAM 480GB" ];
```

## Free space

The check covers writable filesystems on local disks. It skips network and overlay
filesystems, disk images, read-only mounts such as `/nix/store`, and USB sticks in
`/run/media`.

## Checking it now

```sh
systemctl --user start dotfiles-problems.service
journalctl --user -u dotfiles-problems.service
```

Problems found without a desktop wait in `~/.local/state/dotfiles/problems.json`
and appear after login. To repeat today's notifications and disk checks, delete
this file.
