# The work PC, shared by its Arch profile and its NixOS configuration.
{ pkgs, ... }:
{
  imports = [
    ./common.nix
    ../desktop/pc-audio.nix
    ../apps/local-models
    ../arch-mobile-screen.nix
    ../arch-ps5.nix
    ../arch-xdg-links.nix
    ../services/arch-sunshine.nix
    ../services/codex-window.nix
    ../services/energy-meter.nix
    ../apps/dictate.nix
    ../apps/arch-pi.nix
    ../apps/portproton.nix
    ../apps/arch-zen.nix
    ../idea-plugins.nix
  ];

  home.packages = [
    pkgs.photocraft
    # Built from source, which takes too long on the laptop.
    pkgs.deckcraft
    pkgs.gridcraft
    pkgs.wordcraft
    # Mirror and control the Android phone.
    pkgs.scrcpy
    # sync_okular_theme calls kwriteconfig6 from kconfig.
    pkgs.kdePackages.kconfig
    pkgs.kdePackages.okular
  ];

  dotfiles.editableDesktop = true;
  dotfiles.yazi.portproton = true;
  # Keeps the plugins and history of the PC, and ~/.config/nvim is a checkout.
  dotfiles.nvim.standalone = true;
  dotfiles.defaultApps.profile = "pc";
  dotfiles.foot.font-size = "16.1";
  dotfiles.ideaPlugins = {
    ideaVim = true;
    catppuccin = true;
  };
  home.stateVersion = "26.05";
}
