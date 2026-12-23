# Automatic cleanup

| What | Machine | Schedule | Configured in |
| --- | --- | --- | --- |
| User generations older than 30 days, then unused store paths | Both | Weekly user timer `nix-gc` | [common.nix](../nix/home/gws/profiles/common.nix) |
| System generations older than 30 days, then unused store paths | NixOS | Weekly system timer `nix-gc` | [base.nix](../nix/modules/system/base.nix) |
| Duplicate files in new store paths | NixOS | On every store write | [base.nix](../nix/modules/system/base.nix) |
| Duplicate files in new store paths | Arch | On every store write | `/etc/nix/nix.conf`, [by hand](#arch-setup) |
| Old packages in the pacman cache | Arch | Weekly system timer `paccache` | [By hand](#arch-setup) |

Timers catch up after the machine was off. The current generation always stays,
but a rollback can only go back 30 days. Garbage collection also removes every
store path without a GC root, including old builds and development shells. Keep a
build with a `result` link, for example `nix build -o <link>`.

On the laptop, the boot menu can list a deleted system generation until the next
`make switch`. Such an entry does not boot.

Home Manager only installs the timer. It does not write
`~/.config/nix/nix.conf`, because `nix.settings` stays empty there.

## Arch setup

Home Manager cannot change system files on Arch, so run these steps once.

1. Deduplicate new store paths. Restarting the daemon interrupts running builds.

   ```sh
   grep -q '^auto-optimise-store' /etc/nix/nix.conf ||
     echo 'auto-optimise-store = true' | sudo tee -a /etc/nix/nix.conf
   sudo systemctl restart nix-daemon.service
   nix config show auto-optimise-store
   ```

   The last command prints `true`. Existing paths stay as they are. To
   deduplicate them too, run `nix store optimise` once. It reads the whole store.

2. Keep the three latest versions of each package in the pacman cache. This is
   the default of `paccache -r`, which the timer runs, so leave `PACCACHE_ARGS`
   in `/etc/conf.d/pacman-contrib` empty.

   ```sh
   sudo pacman -S --needed pacman-contrib
   paccache -d
   sudo systemctl enable --now paccache.timer
   ```

   `paccache -d` only shows what the timer would remove.

## Checking and running it now

```sh
nix-collect-garbage --delete-older-than 30d --dry-run
systemctl --user list-timers nix-gc.timer
systemctl --user start nix-gc.service
journalctl --user -u nix-gc.service
```

The dry run lists generations without deleting anything. For the system timers,
use `systemctl` and `journalctl` without `--user`.
