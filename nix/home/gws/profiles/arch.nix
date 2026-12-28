{ pkgs, ... }:
{
  imports = [
    ./pc.nix
    ../desktop/arch-commands.nix
    ../arch-fonts.nix
    ../arch-secrets.nix
    ../apps/arch-thunderbird-theme.nix
    ../apps/arch-claude.nix
    ../apps/arch-telegram.nix
  ];

  home.packages = [
    # Needs QEMU from the Arch repositories.
    pkgs.quickemu
    # NixOS gets it from modules/services/pass.nix.
    (pkgs.pass.withExtensions (extensions: [ extensions.pass-otp ]))
  ];

  # These only change the NixOS machines.
  dotfiles.outdatedNotification.ignoredPaths = [
    "nix/hosts/**"
    "nix/profiles/**"
    "nix/home/gws/nixos.nix"
    "nix/home/gws/profiles/gkpc.nix"
    "nix/home/gws/profiles/laptop.nix"
    "nix/home/gws/desktop/nixos-commands.nix"
  ];
  dotfiles.protectStowFiles = true;
  # Scripts of Arch packages, such as HPLIP, run `python3` from PATH and need the
  # modules of the system Python.
  dotfiles.languages.unversionedPython = false;
  home.username = "gws";
  home.homeDirectory = "/home/gws";
}
