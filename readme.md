# GKdots

A personal configuration repository for NixOS and Arch-based Linux, managed with Home Manager.

## 🚀 Quick Start

### NixOS

Follow the [NixOS setup guide](nix/README.md#setup) for a new machine. From the
repository root, check the flake, build the selected host, and activate it.

```sh
make check
make build CONFIGURATION=gklaptop
make switch CONFIGURATION=gklaptop
```

`gklaptop` is the default for build and switch. Set `CONFIGURATION` to select
another host from [`nix/hosts/`](nix/hosts/). More targets are listed in the
[NixOS command reference](nix/README.md#maintenance).

### Arch Linux

The [Arch Home Manager profile](nix/home/gws/profiles/arch.nix) is exposed as
`homeConfigurations."gws@arch"`. Enable `nix-command` and `flakes` in your existing
Nix installation before starting.

1. **Clone the repository.**

   ```bash
   git clone https://github.com/gakawarstone/dotfiles.git ~/dotfiles
   cd ~/dotfiles
   ```

2. **Install the Arch dependencies.**

   ```bash
   sudo pacman -S --needed base-devel
   make init
   ```

3. **Build and activate the Home Manager generation.** Preserve any existing
   files that Home Manager reports as conflicts before retrying activation.

   ```bash
   activation_package=$(nix build --no-link --print-out-paths \
     '.#homeConfigurations."gws@arch".activationPackage') &&
     "$activation_package/activate"
   ```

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
  Both import [`common.nix`](nix/home/gws/profiles/common.nix) for shared settings.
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
- Use [`scripts/clean.sh`](scripts/clean.sh) for Nix garbage collection.
- See the [test commands](nix/README.md#tests) for flake checks and local scenarios.

For the PS5 PRO launcher, local wake-up, and the patched Chiaki-ng Flatpak,
see [PS5 PRO setup](configs/ps5-pro/README.md).
