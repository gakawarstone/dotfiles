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

  dotfiles.protectStowFiles = true;
  # Scripts of Arch packages, such as HPLIP, run `python3` from PATH and need the
  # modules of the system Python.
  dotfiles.languages.unversionedPython = false;
  home.username = "gws";
  home.homeDirectory = "/home/gws";
}
