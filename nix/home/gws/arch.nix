{
  imports = [
    ./common.nix
    ./desktop/arch-commands.nix
    ./arch-opencode.nix
    ./arch-fonts.nix
    ./arch-mobile-screen.nix
    ./arch-ps5.nix
    ./arch-xdg-links.nix
    ./arch-hyprland.nix
    ./foot.nix
    ./quickshell.nix
    ./arch-thunderbird-theme.nix
    ./arch-sunshine.nix
    ./arch-zen.nix
    ./idea-plugins.nix
  ];

  dotfiles.protectStowFiles = true;
  dotfiles.yazi.portproton = true;
  home.username = "gws";
  home.homeDirectory = "/home/gws";
  home.stateVersion = "26.05";
  dotfiles.foot.font-size = "16.1";
  dotfiles.webApps.heliumCommand = "helium-browser";
  dotfiles.ideaPlugins = {
    ideaVim = true;
    catppuccin = true;
  };
}
