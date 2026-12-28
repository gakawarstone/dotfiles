# The work PC on NixOS. On Arch, pacman or an installer provides these programs.
{ pkgs, ... }:
{
  imports = [
    ./pc.nix
    ../apps/thunderbird.nix
    ../desktop/nixos-commands.nix
    ../development.nix
  ];

  home.packages = [
    pkgs.chiaki-ng
    # Compiles the parsers of Neovim, which brings no compiler of its own here.
    pkgs.gcc
    pkgs.obs-studio
    pkgs.quickemu-nixos
    pkgs.tgsend
    pkgs.xdg-utils
  ];

  # These only change the laptop or the PC on Arch.
  dotfiles.outdatedNotification.ignoredPaths = [
    "nix/hosts/gklaptop/**"
    "nix/hosts/vm/**"
    "nix/home/gws/profiles/arch.nix"
    "nix/home/gws/profiles/laptop.nix"
  ];

  home.file.".local/bin/webcam".source = ../../../../bins/webcam;

  # The IDEA from nixpkgs is the unified edition.
  dotfiles.ideaPlugins.profile = "IntelliJIdea2026.2";

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
