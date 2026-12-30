# Personal NixOS configuration

Flake-based NixOS configurations for an x86_64 laptop, a PC and a GNOME VM, with
Home Manager, encrypted secrets, and local packages.

## Hosts

| Host | Profile | Desktop | Personal configuration |
| --- | --- | --- | --- |
| `gklaptop` | Workstation | Hyprland | `gws` Home Manager, development tools, SOPS secrets, eduroam |
| `gkpc` | Workstation | Hyprland | Work PC with NVIDIA, Docker, Steam and the PC profile of `gws`. Built and tested, not installed: the PC still runs Arch. See the [migration plan](../docs/nixos-pc-migration.md) |
| `vm` | Minimal | GNOME | Basic `gws` account, Vim, no personal secrets or development apps |

The VM hardware configuration is a placeholder for evaluation. Replace it with
the target's generated configuration before deployment. The build, test and
switch targets reject the placeholder.

## Layout

```text
flake.nix              Root flake: inputs, overlays, hosts, packages, checks
flake.lock             Locked inputs for the root flake
nix/hosts/<host>/      Host imports, generated hardware, and host settings
nix/profiles/          Shared minimal and workstation configurations
nix/modules/system/    System defaults, basic tools, fonts, SOPS integration
nix/modules/services/  Audio, eduroam, and GnuPG services
nix/modules/desktop/   Desktop sessions and their system requirements
nix/home/gws/          Personal apps, editor, Git, SSH, and secrets
nix/packages/          Local derivations; gkpager owns its adjacent Cargo.lock
nix/overlays/          Local packages and selected tools from unstable nixpkgs
nix/checks/            Formatting, host evaluation, and package build checks
nix/scripts/           Credential maintenance and CI helpers
nix/secrets/           SOPS-encrypted files
nix/docs/              Feature setup and maintenance guides
```

Paths in this guide are relative to the repository root. Hosts choose their
profiles and features in `nix/hosts/<host>/default.nix`. The workstation profile
adds fonts, audio, and support for unfree packages to the
minimal profile. Personal apps are installed through Home Manager for `gws`.
`nix/home/gws/nixos.nix` connects that user configuration to NixOS and imports its
Home Manager and SOPS dependencies.

## Setup

Start from an installed NixOS system with the `nix-command` and `flakes`
experimental features enabled. Clone this repository, then enter its tool shell:

```sh
cd ~/dotfiles
nix develop
```

1. Copy the target's generated hardware configuration into
   `nix/hosts/<host>/hardware-configuration.nix`. Generate it on the target with
   `sudo nixos-generate-config` if needed. Check the host's bootloader settings
   against its actual installation; the current hosts use UEFI/systemd-boot.
2. For the laptop, restore the personal age key for editing secrets and provision
   the host key as described in [SOPS setup](docs/sops.md). The laptop expects the
   SSH host key corresponding to the recipient in `nix/.sops.yaml`. A reinstall with
   a new host key requires adding that recipient and updating the encrypted files.
   The Arch PC decrypts with the personal key, see [Arch PC](docs/sops.md#arch-pc).
3. Set up the laptop's dotfiles using [the dotfiles guide](docs/dotfiles.md).
   Restore personal SSH and GPG keys as needed; they are not part of this
   repository.
4. Stage newly added or moved project files before using Git-backed flake commands:
   `git add <paths>`. The flake only includes files known to Git. Stage encrypted
   secret files, never plaintext keys or credentials.
5. Check the flake, build the chosen host, and apply it.

```sh
make check
make build CONFIGURATION=gklaptop
make -C nix test CONFIGURATION=gklaptop
make switch CONFIGURATION=gklaptop
```

`test` activates the configuration for the running system. `switch` also makes
it the boot default without forcing a bootloader reinstallation. If the initial
installation or bootloader repair requires explicitly installing the bootloader,
use `make -C nix switch-install-bootloader CONFIGURATION=gklaptop`. This also activates
the configuration and makes it the boot default. These commands do not set an
account password; provision that separately on a fresh installation.

## Maintenance

Run these commands from the repository root, `~/dotfiles`.

| Command | Purpose |
| --- | --- |
| `make -C nix fmt` | Format Nix files |
| `make -C nix fmt-check` | Check formatting without changing files |
| `make check` | Check formatting and fully evaluate all host derivations and flake outputs |
| `make check-tests` | Run the behavioral flake checks |
| `make check-overrides` | Find broken links into the checkout, links into other worktrees, programs that hide the Nix version and manual Telegram launchers |
| `make check-packages` | On the PC, compare the pacman packages with [the list](../scripts/arch-packages.txt) |
| `make -C nix check-build` | Build local packages and run the flake checks |
| `make -C nix update` | Update `flake.lock` without activating the system |
| `make build` | Build this machine's configuration and create a `result` link in the repository root |
| `make -C nix test CONFIGURATION=<host>` | Activate a host for the running system |
| `make switch` | Show the package changes, activate the configuration and, on NixOS, update the boot default |
| `make upgrade` | Fast-forward `master` from GitHub and run `make switch`. Stops with uncommitted changes, on another branch or with commits missing on GitHub |
| `make rollback` | Show the package changes and activate the previous generation |
| `make -C nix switch-install-bootloader CONFIGURATION=<host>` | Activate a host, explicitly install the bootloader, and update its boot default |
| `make clean` | Clear Gradle, IntelliJ IDEA, npm, uv and Yarn caches for idle apps, keep the current generation and one rollback, collect unused paths and optimize the Nix store |

Old generations and unused Docker images also expire weekly, see [automatic cleanup](../docs/automatic-cleanup.md).

`build`, `switch`, `rollback` and `clean` work on both machines and
[choose the configuration](../scripts/detect-configuration.sh) themselves.
`CONFIGURATION=<host>` overrides the choice, for example to build another host.
`test` and `switch-install-bootloader` exist only for NixOS. With `DRY_RUN=1`,
`switch` and `rollback` only show the changes.

In the list of changes, `*` marks packages that the configuration installs
directly and `.` marks their dependencies. Repeating `make rollback` goes back
one more generation each time. It does not evaluate the configuration, so it
also works when the configuration is broken. The weekly
[cleanup](../docs/automatic-cleanup.md) limits it to 30 days. Files that programs
write themselves stay as they are, including keys merged into the settings of
Claude Code and Codex.

After `make -C nix update`, review the lockfile
change, run `make check`, then build and apply the selected host. Evaluation
does not verify that downloads or compilation succeed; use `make -C nix check-build`
for local packages or `make build` for the full host. Package checks do not
boot either host.

All local packages are exposed as flake outputs, for example:

```sh
nix build .#gkpager
nix build .#helium
nix build .#codex-bin
nix build .#stud-gk
```

`codex-bin` uses the local binary derivation with dependencies from unstable
nixpkgs. `lazygit`, `opencode`, `pi-coding-agent`, `mistral-vibe`, `uv` and the
Elm 0.19.2 compiler come directly from unstable. These choices are defined once in
`nix/overlays/default.nix`. Other local packages use stable nixpkgs.

`stud-gk` and `herdr-app` automatically download hash-pinned releases from
their public upstreams. `chiller` has no Linux release and is built from source.
After changing its version, refresh the Gradle dependency list:

```sh
$(nix build --no-link --print-out-paths .#chiller.updateDeps)
```

### Telegram on the PC

Home Manager points both `~/.local/bin/Telegram` and `~/.local/bin/telegram-desktop`
at the same official build with self-updates disabled. An older client can
overwrite the account files in the shared profile. Before activation the PC
checks the version headers of `key_datas` and `settingss` and looks for old
commands, desktop entries, autostart entries and D-Bus services. If the data is
newer, update the Nix package first. Never remove the data to bypass this check.

Before the first switch, quit Telegram completely and keep it closed. Run
`make check-overrides` and review the lines marked `telegram`. Back up the
profile and move the old commands and generated launchers outside the search
paths. For the two manual installations on the PC, run this once in Bash:

```bash
(
  set -eu
  umask 077
  cd "$HOME"
  mkdir -p .local/state/dotfiles/backups
  backup=$(mktemp -d .local/state/dotfiles/backups/telegram.XXXXXXXX)
  echo "$HOME/$backup"
  cp -a .local/share/TelegramDesktop "$backup/"
  for path in .local/bin/{Telegram,telegram-desktop} .local/opt/Telegram \
      .local/share/applications/org.telegram.desktop._*.desktop \
      .local/share/dbus-1/services/org.telegram.desktop._*.service; do
    [[ -e $path || -L $path ]] || continue
    mkdir -p "$backup/${path%/*}"
    mv -- "$path" "$backup/$path"
  done
)
```

Check again for remaining `telegram` lines before `make switch`. Keep the
backup private. After switching, log out and back in to refresh the launchers
and session bus. Verify both commands with `readlink -f ~/.local/bin/{Telegram,telegram-desktop}`.
Use the same or a newer client if you need to restore the saved profile.

### Dictation

Dictation is only on the PC and runs offline. `Super+J` starts and stops a
recording, then types its text into the focused window. `Super+Shift+J` cancels it.
A popup of Quickshell at the bottom of the screen shows the microphone level, the
transcription and failures, and also has a button to cancel.

[`dictate`](../packages/dictate) is a small Blood program with two models:

- Parakeet, the default, knows Russian, German, English and other languages. It
  runs on the CPU through
  [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp).
- Telegram's [TinyASR](https://github.com/dkaraush/tinyasr) is much smaller. It
  knows only Russian and English and picks one language per recording.

**Dictation** in the launcher selects the model for the next recording. The choice is
in `~/.config/dictate/settings.json`. Without a valid file `dictate` uses Parakeet.

If the text could not be typed, the recording stays in
`~/.local/state/dotfiles/dictation.wav` until the next one, and
`dictate transcribe FILE` prints its text.

### Claude Code, Codex, T3 Code and Zen

`claude`, `codex`, `t3code` and, on the PC, `zen-browser` install their newest
release when they start. The launcher in [auto-update](packages/auto-update)
compares versions, builds a newer release with Nix and then starts it.

- In a terminal the program waits for the update. Ctrl-C skips it.
- T3 Code also waits and shows a notification. Links opened while it runs do not
  start an update.
- Without a terminal, for example in T3 Code or a script, the installed version
  starts at once and the update runs in the background for the next start, at most
  once an hour.
- Zen always starts at once. A notification says when the update is ready for the
  next start or has failed.
- If the check or the build fails, the installed version starts.

T3 Code follows its nightly releases. Updates live outside the Home Manager
generation, linked from `~/.local/state/dotfiles/auto-update` next to the logs, and
an update deletes the one before it. The versions in this repository are the
fallback, and they take over again once they are newer.
`DOTFILES_PINNED=1 claude` starts the version from the repository.

Do not run `claude update` or the official installer. Both create a separate
installation behind `~/.local/bin/claude`, which hides this launcher.
`make check-overrides` finds it. On the PC, Home Manager owns that path.

### Codex window

The five-hour Codex limit window starts with the first request. On the PC,
`codex-window.timer` checks every 10 minutes whether a window is running. Reading
the limits costs no usage. If no window is running,
[codex-window.py](home/gws/services/codex-window.py) sends one short request to
`gpt-6-luna` with low effort and checks that the window has started.

- It sends nothing if the weekly limit is used up or the limits are unknown.
- It sends at most one request an hour. If a request fails, the service stays
  failed until a window runs or the next request succeeds.
- The limit belongs to the account, so the laptop does not need this timer.
- The service uses the Codex version of this repository, not the newest release.

```sh
systemctl --user list-timers codex-window.timer
journalctl --user --unit codex-window.service
```

## Game library

Edit the shared list in [games.nix](home/gws/desktop/games.nix) and rebuild the
Home Manager profile. Keep each `id` equal to the existing desktop filename
without `.desktop`. Use a unique ID and one launch method per game. The
`steam` helper takes the ID, display name and numeric app ID as strings.
For PortProton, set `portProton` to the absolute Windows executable path.
For a native game, supply an argument list. For example, inside `games`:

```nix
{
  id = "example";
  name = "Example";
  icon = "applications-games";
  cover = "${home}/Games/Example/cover.jpg";
  artwork = "${home}/Games/Example/banner.jpg";
  command = [ "${home}/Games/Example/play" "--fullscreen" ];
  cwd = "${home}/Games/Example";
  env.MANGOHUD = "1";
  gamescope = [ "-W" "1920" "-H" "1080" "-f" ];
}
```

Only `id`, `name`, `icon` and the launch method are required. Use string paths
for local assets so Nix never imports them. The optional `rules` string contains
Hyprland Lua, as in the RDR2 entry. The optional `tryExec` names a program that
must be installed for the desktop shortcut to appear. Reload Hyprland after changing rules.
Gamescope must be on PATH when enabled. The wrapper applies environment and
Gamescope to the command it starts. For games started by an already running
Steam client, configure game-specific options in Steam using `%command%`.

Home Manager puts shortcuts in the profile's `share/applications`. Existing
user shortcuts with the same filename take precedence in desktop menus and
remain untouched. To use the generated command there too, move the old file
outside the applications directory after verifying the new shortcut.
Quickshell uses the generated command immediately on reopening the menu.
It merges `$XDG_CONFIG_HOME/dotfiles/games.json` with installed Steam manifests
by app ID and filters matching desktop IDs. It skips missing PortProton games,
keeps Steam cache art and play times, and still discovers other local and PS5
shortcuts. Without the catalogue it falls back to automatic discovery.

## Tests

Run `make check-tests` from the repository root to run the behavioral
checks below. `make check` checks formatting and evaluates the flake.
`make -C nix check-build` runs the full flake checks and builds local packages.

| Flake check | Test files |
| --- | --- |
| `agent-settings` | `tests/test_merge_settings.py`, and `nix/checks/agent-settings.nix` verifies the shared instructions and Claude Code skills in both profiles |
| `shared-skill-targets` | `tests/shared-skill-targets.sh` |
| `fish-config` | `tests/check_fish.py` with Fish from Nix |
| `mutable-config-targets` | All `tests/test_*_ownership.py` |
| `thunderbird-policy` | `tests/test_thunderbird_policy.py` |
| `machine-commands` | `tests/test_machine_commands.py` checks how `make` chooses a configuration and what it runs on NixOS. `tests/test_check_overrides.py` checks the scan for overrides. `tests/test_arch_packages.py` checks the pacman list and its comparison. `tests/test_upgrade.py` checks when `make upgrade` stops |
| `desktop-config` | `nix/checks/desktop-config.nix` verifies both profiles, shared web apps, theme links and bundled widgets |
| `problem-notification` | `nix/checks/problem-notification.nix` verifies that every user service and timer reports its failure |
| `desktop-scripts` | `tests/test_hyprland_profiles.lua`, `tests/test_ipad_idle.lua`, `tests/test_game_library.py`, `tests/test_hyprland_autostart.py`, `tests/test_codex_usage.py`, `tests/test_ps5_pro.py`, `tests/test_codex_window.py`, `tests/test_lock.py`, `tests/test_media_spectrum.py`, `tests/test_outdated_notification.py`, `tests/test_problem_notification.py`, `tests/test_screen.py`, `tests/test_screen_time.py`, `tests/test_toggle_theme.py`, `tests/test_worktree_cleanup.py`, `configs/quickshell/.config/quickshell/scripts/test_hsfl_vpn.py`, `configs/quickshell/.config/quickshell/scripts/test_claude_usage.py` |
| `auto-update` | `tests/test_auto_update.py` |
| `key-backup` | `tests/test_key_backup.py` creates, checks and interrupts `key-backup` with test keys, and runs the commands of the recovery guide in an empty home. It needs the Nix sandbox, because GPG would otherwise use the agent of the login session |
| `local-models` | `tests/test_download_models.py`, `tests/test_local_qwen_server.py` |
| `sunshine-config-sync` | `tests/test_sunshine_config_sync.py` |

Build an individual check by name for a focused run.

```sh
nix build --no-link --no-update-lock-file .#checks.x86_64-linux.desktop-scripts
```

Run the same Python tests directly when working on a script. The settings merge
tests are skipped unless `tomlkit` is importable.

```sh
nix shell --no-update-lock-file --inputs-from . \
  nixpkgs#python3 nixpkgs#gawk nixpkgs#jq nixpkgs#util-linux \
  --command python3 -B -m unittest discover -s tests
```

The application smoke checks use installed binaries. Some use the active
Home Manager configuration. Run the relevant check on a machine with the
listed prerequisites.

| Application | Command | Prerequisites |
| --- | --- | --- |
| Fish | `python3 -B tests/check_fish.py configs/fish/.config/fish` | Arch system Fish at `/usr/bin/fish` |
| GTK 4 | `xvfb-run -a /usr/bin/python3 -B tests/check_gtk4.py ~/.config/gtk-4.0` | System Python with PyGObject, GTK 4, Xvfb, and the active Mocha theme |
| Lazygit | `python3 -B tests/check_lazygit.py` | Git, Lazygit configured to call `gkpager`, and `gkpager` in `PATH` |
| Okular | `xvfb-run -a python3 -B tests/check_okular.py` | `okular` in `PATH`, installed color schemes, Xvfb, and `xwininfo` |
| OpenCode | `python3 -B tests/check_opencode.py` | Node.js and the installed OpenCode config. The Python script runs the JavaScript check with isolated state. |
| Thunderbird | `python3 -B tests/check_thunderbird_theme.py` | `thunderbird` in `PATH`. Pass the path to the policy-enabled launcher as an argument to check policy installation. |
| Yazi | `python3 -B tests/check_yazi.py configs/yazi/.config/yazi` | `yazi` in `PATH` |
| Zathura | `xvfb-run -a python3 -B tests/check_zathura.py` | `zathura` with a PDF plugin in `PATH`, installed config, Xvfb, and `xwininfo` |

Complete Lazygit's first-run prompt before running its check. The repository
config uses `git.diffRenderers`, which requires Lazygit 0.64 or newer.

The rollback scenario runs separately in a NixOS VM on a machine with KVM.
See the [laptop rollback guide](docs/dotfiles.md#laptop-trial-and-rollback).
`make rollback` has its own VM test:

```sh
nix build --no-link --impure --file tests/generation-rollback.nix
```

[`tests/gkpc-vm.nix`](../tests/gkpc-vm.nix) boots the complete configuration of the
PC, logs in to Hyprland, checks programs and settings, and locks and unlocks the
screen. It needs KVM, 10 GB of free memory and the 37 GiB system, and takes about a
minute once that is built. The output has screenshots.

```sh
nix build -L --impure --file tests/gkpc-vm.nix --out-link /tmp/gkpc-vm
```

It cannot cover the graphics card, the two monitors, Bluetooth, the wallpaper, or
anything that needs a network or the real secrets.

### Arch bootstrap

[`tests/bootstrap/run.sh`](../tests/bootstrap/run.sh) runs `make bootstrap`,
`switch` and `rollback` in a fresh Arch Linux container and removes it afterwards.
It needs Podman, downloads about 1 GB and takes one to three minutes.

```sh
bash tests/bootstrap/run.sh
```

It covers the pacman packages, Nix with its daemon under systemd, enabling
flakes, all links, ownership checks and activation steps of the Arch profile, user
timers, an existing file in the way, a missing SOPS key, a second run, and
switching and rolling back.

It does not cover:

- The large packages. [`slim.nix`](../tests/bootstrap/slim.nix) replaces them,
  because the full profile takes 14 GB and compiles several programs.
- The optional installers, apart from rejecting unknown names.
- Anything graphical, the GPU, sound, real devices, or the kernel and boot loader.
- A real login, SDDM, and restoring secrets.
- pacman's questions, because the test uses `YES=1`.

## Continuous integration

[`ci.yml`](../.github/workflows/ci.yml) runs on every pull request and on every
push to `master`. Evaluation never decrypts SOPS files, and all flake inputs are
public. The only secret is `CACHIX_AUTH_TOKEN`, for the [binary cache](#binary-cache).

| Job | What it does |
| --- | --- |
| Format and evaluate | `make check` and [`make check-laptop-builds`](#binary-cache) |
| Tests | `make check-tests` |
| Build parts of the PC | Compiles the NVIDIA modules for the kernel of `gkpc`, builds its initrd and checks its udev, sysctl and modprobe settings. The complete system is too big for a runner |
| Bootstrap Arch Linux | Pull requests only. [`make bootstrap` in a container](#arch-bootstrap) |
| Build `<package>` | On pull requests, builds each local package whose derivation differs from `master`. On `master`, builds what the [binary cache](#binary-cache) lacks |
| CI | Combines the results above. Branch protection should require only this check |

[`affected-packages.sh`](scripts/affected-packages.sh) compares derivations, so a
change in `flake.lock`, the overlay or a shared helper counts too. Unfree
packages are built as well, but never published. The
only exception is `helvetica-255`: its download site blocks automated clients.
CI shows a warning when that package changes. Exceptions are listed in the
script. CI never builds whole systems, nor upstream packages adjusted in the
overlay, such as `legcord`.

[`update-flake-lock.yml`](../.github/workflows/update-flake-lock.yml) updates
`flake.lock` every Monday, runs the same checks and opens a pull request from
`chore/update-flake-lock`. It reports the result as the commit status `CI`,
because GitHub does not start workflows for that pull request on its own. The
"Approve workflows to run" button there is optional. The workflow needs
"Allow GitHub Actions to create and approve pull requests" under
Settings > Actions > General. GitHub pauses schedules after 60 days without
repository activity.

### Binary cache

CI publishes the packages in
[`cached-packages.json`](scripts/cached-packages.json) to
<https://gakawarstone.cachix.org>, so the laptop downloads them instead of compiling
them. The cache is public: list only packages whose license allows redistribution.
A listed package must also be in `packages` in [`flake.nix`](../flake.nix). `opencode`
is there because building it on the laptop needs more free space than it has.

`make check-laptop-builds` fails if the laptop would have to build a package that
neither this cache nor `cache.nixos.org` has. That happens mostly after an update of
`flake.lock`. Then publish the package as above, or wait until `cache.nixos.org` has
it. Packages that are cheap to build or must not be published belong in
[`local-builds.json`](scripts/local-builds.json) with the reason. The check only
looks up store paths, so it needs no build and no free space.

Pull requests publish what they build. After a merge, `master` builds whatever is
still missing. Update the laptop once CI has finished, otherwise it compiles
the missing packages itself.

[`base.nix`](modules/system/base.nix) enables the cache on NixOS. Until such a
generation is active, `make switch` builds with sudo to use the cache anyway.

On Arch, add these settings to `/etc/nix/nix.conf` and restart `nix-daemon`:

```ini
extra-substituters = https://gakawarstone.cachix.org
extra-trusted-public-keys = gakawarstone.cachix.org-1:/7OF/5iTdONA4XPxuCK3jgPORZ6gqVhorrIMn4btW84=
```

To replace an expired token, create one with write access in the cache's settings
and run `gh secret set CACHIX_AUTH_TOKEN`.

## Java SDKs

Both machines provide Java 25 as the default (`java` and `javac`),
with Java 21 and Java 24 available alongside it. Stable SDK paths for IntelliJ and
Gradle are `~/.jdks/java-21`, `~/.jdks/java-24`, and `~/.jdks/java-25`;
on the laptop, `JAVA_HOME`, `JAVA_21_HOME`, `JAVA_24_HOME`, and `JAVA_25_HOME` also
point to the corresponding JDKs. After applying the configuration, log in again to
refresh the session variables.

Use Java 24 for a project in its terminal, in Bash:

```sh
export JAVA_HOME="$HOME/.jdks/java-24"
export PATH="$JAVA_HOME/bin:$PATH"
./gradlew build
```

For a Kotlin JVM project, select its compiler and test toolchain in
`build.gradle.kts`:

```kotlin
kotlin {
    jvmToolchain(24)
}
```

If Gradle does not discover the SDK directories, add this to the project's
`gradle.properties`:

```properties
org.gradle.java.installations.fromEnv=JAVA_21_HOME,JAVA_24_HOME,JAVA_25_HOME
```

In IntelliJ, add `~/.jdks/java-24` as an SDK and select it as both the project's
SDK and Gradle JVM. Gradle requires 8.14 or newer to run on Java 24, and 9.1.0 or
newer to run on Java 25; use the project's Gradle wrapper.
See the [Gradle compatibility matrix](https://docs.gradle.org/current/userguide/compatibility.html)
and [Kotlin toolchain documentation](https://kotlinlang.org/docs/gradle-configure-project.html#gradle-java-toolchains-support).

Java 24 comes from the separately locked `nixpkgs-java24` input (NixOS 25.05),
because current Nixpkgs removed it after end of life. That input supplies only
the Java 24 SDK; the rest of the system stays on the main package inputs.

Feature guides: [dotfiles](docs/dotfiles.md), [shared skills](docs/shared-skills.md), [SOPS](docs/sops.md),
[HS Flensburg Git](docs/hsflensburg.md), [eduroam](docs/eduroam.md),
[SSH](docs/ssh.md), [languages](docs/languages.md), [password store](docs/pass.md), and
[Energy Meter](docs/energy-meter.md).
