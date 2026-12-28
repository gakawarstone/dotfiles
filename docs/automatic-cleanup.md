# Automatic cleanup

| What | Machine | Schedule | Configured in |
| --- | --- | --- | --- |
| User generations older than 30 days, then unused store paths | Both | Weekly user timer `nix-gc` | [common.nix](../nix/home/gws/profiles/common.nix) |
| System generations older than 30 days, then unused store paths | NixOS | Weekly system timer `nix-gc` | [base.nix](../nix/modules/system/base.nix) |
| Duplicate files in new store paths | NixOS | On every store write | [base.nix](../nix/modules/system/base.nix) |
| Duplicate files in new store paths | Arch | On every store write | `/etc/nix/nix.conf`, [by hand](#arch-setup) |
| Docker images without a container for 30 days | Both | Weekly user timer `docker-image-cleanup` | [docker-image-cleanup.nix](../nix/home/gws/services/docker-image-cleanup.nix) |
| T3 Code worktrees with a merged pull request, [report only for now](#t3-code-worktrees) | Both | Weekly user timer `worktree-cleanup` | [worktree-cleanup.nix](../nix/home/gws/services/worktree-cleanup.nix) |
| Old packages in the pacman cache | Arch | Weekly system timer `paccache` | [By hand](#arch-setup) |

Timers catch up after the machine was off. The current generation always stays,
but a rollback can only go back 30 days. Garbage collection also removes every
store path without a GC root, including old builds and development shells. Keep a
build with a `result` link, for example `nix build -o <link>`.

On the laptop, the boot menu can list a deleted system generation until the next
`make switch`. Such an entry does not boot.

Home Manager only installs the timer. It does not write
`~/.config/nix/nix.conf`, because `nix.settings` stays empty there.

## Docker images

Docker does not record when an image was last used, and `docker image prune
--filter until=` goes by the creation date. The hourly `docker-image-usage` timer
therefore notes which images have a container, running or stopped, in
`~/.local/state/docker-image-cleanup/last-used.json`. The weekly timer removes
images without one for 30 days, including local builds that cannot be pulled again.
Volumes are never touched.

- An image starts its 30 days when it is first seen, so nothing is removed in the
  first month.
- Two uses go unnoticed: a container that starts and disappears between two hourly
  checks, and an image used only as a base for builds.
- To keep an image, leave a stopped container: `docker create --name keep-<name> <image>`.
- If tracking stops for more than two days, that time does not count.

## T3 Code worktrees

`worktree-cleanup` lists every folder in `~/.t3/worktrees` with its size, its
uncommitted changes, its pull request and the reasons to keep it. It deletes
nothing. The weekly timer writes the same report to the journal.

With `--remove`, it deletes the worktrees that pass every check. To let the timer do
that, set `removeWorktrees = true` in
[worktree-cleanup.nix](../nix/home/gws/services/worktree-cleanup.nix).

A worktree goes only if all of this is true:

- GitHub has a pull request for its branch that was merged more than 14 days ago,
  and none that is open. HEAD is the last commit of that pull request, so all commits
  are on GitHub even after a squash or rebase.
- Git reports no changes, untracked files, stash of the branch, unfinished merge or
  rebase, detached HEAD, lock, or commits that only the log of HEAD knows.
- It has no checked out submodule and no nested repository. Git does not remove a
  worktree with a submodule unless forced.
- Its ignored files are only `node_modules`, `.venv`, `.gradle`, `.kotlin`,
  `__pycache__`, the caches of mypy, pytest and Ruff, or a `result` link into the Nix
  store. Any other ignored file keeps it, for example `.env`, a database or `dist`.
- No process has its working directory or an open file there. No Docker container,
  running or stopped, mounts it or was started from it by Compose.
- Its T3 Code threads are settled or archived, not pinned, and unchanged for 7 days.
- No file in it changed for 7 days.
- No link in the home folder, `/etc`, `/usr/local` or another worktree leads into it,
  and no configuration that starts programs names it.

A check that cannot be done also keeps the worktree. If GitHub, Docker or the T3 Code
database does not answer, everything stays, the service fails, and it tries again
twice, 30 minutes apart. Before each removal, the checks run again. Only the search
for links reuses a result, for up to a minute.

The local branch always stays. When a thread continues, T3 Code creates its missing
worktree again from that branch, without the ignored files.

- For processes of other users, such as root, only the command line is visible. A
  root process that merely has its working directory in a worktree goes unnoticed.
- T3 Code has its own storage cleanup, which is off. It does not know the 14 days
  after a merge, so leave it off.
- `uv` and `pnpm` share files between worktrees through hard links. The report says how
  much space a removal really frees, which is less than the sum of the sizes.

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

The dry run lists generations without deleting anything. To see which Docker
images would go now, run this from the repository root:

```sh
python3 nix/home/gws/services/docker-image-cleanup.py clean --dry-run
```

To see which T3 Code worktrees would go, run `worktree-cleanup`. The last weekly
report is in the journal:

```sh
journalctl --user -u worktree-cleanup.service
```

For the system timers,
use `systemctl` and `journalctl` without `--user`.
