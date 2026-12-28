{ pkgs, ... }:
{
  imports = [
    ./common.nix
    ../desktop/arch-commands.nix
    ../desktop/pc-audio.nix
    ../apps/local-models
    ../arch-fonts.nix
    ../arch-mobile-screen.nix
    ../arch-ps5.nix
    ../arch-secrets.nix
    ../arch-xdg-links.nix
    ../apps/arch-thunderbird-theme.nix
    ../services/arch-sunshine.nix
    ../services/codex-window.nix
    ../services/energy-meter.nix
    ../apps/arch-claude.nix
    ../apps/arch-handy.nix
    ../apps/arch-pi.nix
    ../apps/arch-portproton.nix
    ../apps/arch-telegram.nix
    ../apps/arch-zen.nix
    ../idea-plugins.nix
  ];

  home.packages = [
    # Started by the dictation shortcuts in Hyprland.
    pkgs.dictate
    pkgs.photocraft
    # Built from source, which takes too long on the laptop.
    pkgs.deckcraft
    pkgs.gridcraft
    pkgs.wordcraft
    # Needs QEMU from the Arch repositories.
    pkgs.quickemu
    # Used by the webcam command.
    pkgs.scrcpy
    # sync_okular_theme calls kwriteconfig6 from kconfig.
    pkgs.kdePackages.kconfig
    pkgs.kdePackages.okular
    # The laptop gets it from modules/services/pass.nix.
    (pkgs.pass.withExtensions (extensions: [ extensions.pass-otp ]))
  ];

  # These only change the laptop.
  dotfiles.outdatedNotification.ignoredPaths = [
    "nix/hosts/**"
    "nix/profiles/**"
    "nix/home/gws/nixos.nix"
    "nix/home/gws/profiles/laptop.nix"
    "nix/home/gws/desktop/laptop-commands.nix"
  ];
  dotfiles.protectStowFiles = true;
  dotfiles.editableDesktop = true;
  dotfiles.yazi.portproton = true;
  dotfiles.nvim.standalone = true;
  # Scripts of Arch packages, such as HPLIP, run `python3` from PATH and need the
  # modules of the system Python.
  dotfiles.languages.unversionedPython = false;
  home.username = "gws";
  home.homeDirectory = "/home/gws";
  dotfiles.defaultApps.profile = "arch";
  home.stateVersion = "26.05";
  dotfiles.foot.font-size = "16.1";
  dotfiles.ideaPlugins = {
    ideaVim = true;
    catppuccin = true;
  };
}
