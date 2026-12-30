# Dotfiles guides

Start with the [installation instructions](../readme.md), the [NixOS command reference](../nix/README.md)
and the [tests](../nix/README.md#tests).

## Making changes

- Add shared settings to [common.nix](../nix/home/gws/profiles/common.nix).
  [The PC](../nix/home/gws/profiles/pc.nix) and [the laptop](../nix/home/gws/profiles/laptop.nix)
  select machine-specific features. The PC runs [Arch](../nix/home/gws/profiles/arch.nix)
  and has a [NixOS profile](../nix/home/gws/profiles/gkpc.nix) for later. On Arch, [some packages](../readme.md#arch-linux)
  stay in pacman.
- Use [configs.nix](../nix/home/gws/apps/configs.nix) for simple application files,
  [web-apps.nix](../nix/home/gws/desktop/web-apps.nix) for browser launchers and
  [services](../nix/home/gws/services/) for background processes.
  For paths that may still belong to Stow, declare home-relative
  `dotfiles.protectedFiles` alongside the file definitions. Preserve custom
  migration checks for applications with writable state.
- [config.fish](../configs/fish/.config/fish/config.fish) holds the whole fish startup
  for both machines and is the only place that orders `PATH`: `~/.local/bin`, Nix,
  then npm, Bun, .NET, Cargo, Android and Swift. [fish.nix](../nix/home/gws/fish.nix)
  installs fish, Starship, zoxide and the Catppuccin themes.
- The [desktop module](../nix/home/gws/desktop/) selects editable links on Arch
  and generation snapshots on the laptop. Both use [one theme selector](../nix/home/gws/desktop/theme.nix).
  See [laptop setup and rollback](../nix/docs/dotfiles.md).
- [Quickshell](../configs/quickshell/.config/quickshell/README.md) creates a bar for
  each screen. Start shared processes once in `shell.qml`, outside the screen loop.
  List runtime dependencies in [the Nix wrapper](../nix/modules/desktop/quickshell.nix)
  and the [Arch packages](../Makefile) when required.
- Add local packages to `localPackages` in [the overlay](../nix/overlays/default.nix).
  The flake exports and checks that set automatically.
- [Neovim](../configs/nvim/README.md) uses the same files and plugin versions on both
  machines. Arch links to the editable checkout, the laptop to the Nix store.
- Add command-line tools to [the shared list](../nix/home/gws/cli-tools.nix). On
  Arch, copies in `~/.npm-global`, `~/.bun`, `~/.cargo` and `~/.local/bin` come
  first in `PATH` and hide the Nix versions until they are removed.

## Setup and maintenance

- [Programming languages](../nix/docs/languages.md): versions, Python on Arch, moving from pacman
- [SOPS](../nix/docs/sops.md), [SSH](../nix/docs/ssh.md), [password store](../nix/docs/pass.md)
- [Key archive and recovery](key-recovery.md): `key-backup` saves and checks the SOPS, GPG and SSH keys
- [eduroam](../nix/docs/eduroam.md), [HS Flensburg](../nix/docs/hsflensburg.md)
- [Shared skills](../nix/docs/shared-skills.md), [IDEA plugins](../nix/docs/idea-plugins.md), [Zen](../configs/zen/readme.md), [Catppuccin userstyles](catppuccin-userstyles.md)
- [Audio devices](audio-devices.md): names, automatic selection, microphone and codec
- [Idle lock](idle-lock.md): when the screen locks, what holds it back, how to turn it off
- [Automatic cleanup](automatic-cleanup.md) of Nix generations, Docker images and the pacman cache
- [Update notification](outdated-notification.md): when a machine is behind `master`, and `make upgrade`
- [Problem notifications](problem-notification.md): failed services, disks and free space
- [Local models](local-models.md) for llama.cpp on the PC
- [Energy Meter](../nix/docs/energy-meter.md), [Screen Time](../packages/screen-time/README.md)
- [PS5 Pro](../configs/ps5-pro/README.md), [iPad](../configs/sunshine-ipad/README.md)
- [Moving the PC to NixOS](nixos-pc-migration.md), [Arch audit notes](arch-host-config-audit.md), [audio report](audio_fix_report.md), [VA-API notes](readme-vaapi.md)
