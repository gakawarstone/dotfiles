# GKdots

A personal configuration repository for NixOS and Arch-based Linux, managed with Home Manager.

## 🚀 Quick Start

The same commands work on both machines. Run them from the repository root.

| Command | Purpose |
| --- | --- |
| `make bootstrap` | Set up a clean Arch Linux |
| `make build` | Build the configuration without applying it |
| `make switch` | Show which packages are added, updated and removed, then apply |
| `make upgrade` | Fast-forward `master` from GitHub, then `make switch`. Stops on local changes |
| `make rollback` | Return to the previous generation, also showing the changes |

They choose the configuration from `/etc/os-release` and, on NixOS, the
hostname: `gws@arch` on Arch, a host from [`nix/hosts/`](nix/hosts/) on NixOS.
An unknown machine stops with an error. `CONFIGURATION=<name>` overrides the
choice. `make switch DRY_RUN=1` and `make rollback DRY_RUN=1` only show the
changes and, on Arch, check for files that are in the way.

### NixOS

Follow the [NixOS setup guide](nix/README.md#setup) for a new machine. From the
repository root, check the flake, build the selected host, and activate it.

```sh
make check
make build CONFIGURATION=gklaptop
make switch CONFIGURATION=gklaptop
```

Once the machine is called `gklaptop`, `CONFIGURATION` can be left out. More
targets are listed in the [NixOS command reference](nix/README.md#maintenance).

### Arch Linux

The [Arch Home Manager profile](nix/home/gws/profiles/arch.nix) is exposed as
`homeConfigurations."gws@arch"`. It is written for the user `gws` and links to
files in `~/dotfiles`.

1. **Clone the repository.** Log in as `gws`, a user with `sudo`.

   ```bash
   sudo pacman -Syu --needed git make
   git clone https://github.com/gakawarstone/dotfiles.git ~/dotfiles
   cd ~/dotfiles
   ```

2. **Run the setup.** Add `YES=1` to skip pacman's questions.

   ```bash
   make bootstrap
   ```

   It installs the missing packages, upgrading the system if there are any. Nix
   comes from the Arch package with `nix-daemon.service`, unless another Nix is
   present. The setup then enables flakes in `/etc/nix/nix.conf` and applies the
   profile. Running it again only does what is missing.

   Setup replaces the stock Arch swaylock PAM rules to allow
   [unlimited password attempts at the lock screen](docs/idle-lock.md#password-attempts-on-arch).
   Custom PAM rules stop setup and stay untouched.

   Home Manager preserves existing user files. If one is in the way, activation stops
   before changing anything and names it. Move the file aside and run the
   command again. The only files it edits are the settings of Claude Code,
   Codex and Pi, where it [sets the shared keys](nix/docs/dotfiles.md) and keeps the rest.

   No secrets are needed. If the SOPS key is missing, the setup says how to
   restore it. Until then WakaTime, tgsend and GitLab have no credentials, and Git
   has no identity to commit with.

3. **Choose optional installers.** They need `sudo`, a device or manual steps, so
   the setup only lists them, with a mark for those already installed. Name the
   ones to run:

   ```bash
   make bootstrap INSTALLERS="desktop orbit"
   ```

   | Name | Installs |
   | --- | --- |
   | `system` | All [pacman packages of the work PC](scripts/arch-packages.txt), with the NVIDIA driver. Needs multilib |
   | `desktop` | Hyprland, Quickshell and other parts of the session |
   | `orbit` | SDDM with the Orbit login screen, after `desktop` |
   | `thunderbird-policy` | Catppuccin theme for Thunderbird |
   | `zen-policy` | [Extensions and settings for Zen](configs/zen/readme.md) |
   | `ps5-pro`, `ps5-games` | [PS5 streaming](configs/ps5-pro/README.md) |
   | `ipad-screen` | [iPad as a screen](configs/sunshine-ipad/README.md), from inside Hyprland |
   | `energy-meter` | Access to the CPU energy counter for [Energy Meter](nix/docs/energy-meter.md) |
   | `split-dns` | Only university names use the DNS servers of the [HSFL VPN](nix/docs/hsflensburg.md) |
   | `waydroid-docker` | Internet access for Waydroid while Docker is running, needs `system` |

4. **Install the remaining apps.** The profile expects Thunderbird, but does not
   install it. Then log in again.

Apply later changes with `make switch`, or fetch and apply them with `make upgrade`.
A [daily notification](docs/outdated-notification.md) says when the machine is behind `master`.

Programs come from Nix where that works on Arch. The rest of the work PC is in
[`scripts/arch-packages.txt`](scripts/arch-packages.txt). `make check-packages`
shows what the list and the system do not share. The desktop needs these from pacman:

| Packages | Reason |
| --- | --- |
| `swaylock` | Checks the password through the system's PAM |
| `hyprland`, `hyprpaper`, `xdg-desktop-portal-hyprland` | Belong to the system's GPU driver and login session, and must match each other |
| `quickshell`, `qt6-5compat`, `python`, `python-pillow`, `libpulse` | Quickshell needs the system's GPU driver, and the panel runs the system Python and `parec` |
| `wofi` | The Nix version passes its library paths to every program it starts |
| `flatpak`, `sddm` | Need system services |
| `yad`, `cabextract`, `perl-image-exiftool`, `mesa-utils`, `vulkan-tools`, `lib32-gnutls` | PortProton in `~/PortProton` runs the system's programs and 32-bit libraries |
| `steam-devices` | Its udev rule lets Sunshine send touch and keyboard input from the iPad |
| `gvfs` | Runs the trash, network folders and phones for Nautilus from Nix |
| `brightnessctl` | Not tested from Nix on Arch yet |

A pacman copy of a program that now comes from Nix does no harm, because the Nix
profile comes first in `PATH`. Before removing one, check that no other package
needs it.

Both machines use the same theme selector. The first activation reads the
old Hyprland theme link and defaults to Mocha. Use `toggle_theme` after
activation. On Arch, edits to existing desktop files in `~/dotfiles` are live.
Reapply Home Manager after adding, removing or renaming top-level files in
Hyprland, Quickshell, Kaufland or Parcel Tracker.

For Zen, apply Home Manager again after the browser creates its default
profile on first launch. See the [Zen setup](configs/zen/readme.md).

## 📂 Project Structure

- [`flake.nix`](flake.nix) declares the NixOS hosts, the standalone Arch Home
  Manager configuration, packages, and checks.
- [`nix/hosts/`](nix/hosts/) contains host configurations.
  [`nix/profiles/`](nix/profiles/) contains shared NixOS profiles.
- [`nix/home/gws/`](nix/home/gws/) contains Home Manager modules.
  [`arch.nix`](nix/home/gws/profiles/arch.nix) selects them for Arch, and
  [`laptop.nix`](nix/home/gws/profiles/laptop.nix) selects them for the NixOS laptop.
  [`gkpc.nix`](nix/home/gws/profiles/gkpc.nix) prepares the PC for NixOS.
  All import [`common.nix`](nix/home/gws/profiles/common.nix) for shared settings.
- [`configs/`](configs/) contains application configs. [`bins/`](bins/) contains
  personal commands and launchers that Home Manager can install.
- [`packages/`](packages/) contains local sources, including Quickshell widgets
  and older desktop builds. [`nix/packages/`](nix/packages/) contains Nix build recipes.
- [`scripts/`](scripts/) contains maintenance scripts and standalone installers.
  [`wallpapers/`](wallpapers/) contains desktop backgrounds.
- [`legacy/`](legacy/) holds archived configs and scripts.
  The [documentation index](docs/README.md) links to setup guides and maintenance notes.

## 📝 Maintenance

- Add an application config under `configs/` and connect it through a Home Manager module.
- Add a personal command under `bins/` and install it through a Home Manager module.
- Run `make check-overrides` to find links and programs in the home directory that bypass this repository.
- Use [`scripts/clean.sh`](scripts/clean.sh) for Nix garbage collection.
- See the [test commands](nix/README.md#tests) for flake checks and local scenarios.

For the PS5 PRO launcher, local wake-up, and the patched Chiaki-ng Flatpak,
see [PS5 PRO setup](configs/ps5-pro/README.md).
