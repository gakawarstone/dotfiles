{
  imports = [
    ./shared-skills.nix
    ./codex.nix
    ./arch-bat.nix
    ./arch-lazygit.nix
    ./arch-zathura.nix
    ./arch-opencode.nix
    ./arch-starship.nix
    ./arch-yazi.nix
    ./arch-okular.nix
    ./arch-fish.nix
    ./arch-gtk4.nix
    ./arch-fonts.nix
    ./gtk3.nix
    ./herdr.nix
    ./arch-screen.nix
    ./arch-toggle-theme.nix
    ./arch-tgsend.nix
    ./arch-mobile-screen.nix
    ./arch-webcam.nix
    ./stay.nix
    ./arch-ps5.nix
    ./arch-xdg-links.nix
    ./arch-lock.nix
    ./arch-hyprland.nix
    ./foot.nix
    ./quickshell.nix
    ./arch-thunderbird-theme.nix
    ./arch-sunshine.nix
    ./arch-zen.nix
    ./ideavim.nix
    ./idea-plugins.nix
  ];

  home.username = "gws";
  home.homeDirectory = "/home/gws";
  home.stateVersion = "26.05";
  dotfiles.foot.font-size = "16.1";
  dotfiles.ideaPlugins = {
    ideaVim = true;
    catppuccin = true;
  };
}
