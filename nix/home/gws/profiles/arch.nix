{
  imports = [
    ./common.nix
    ../desktop/arch-commands.nix
    ../apps/arch-local-qwen.nix
    ../arch-fonts.nix
    ../arch-mobile-screen.nix
    ../arch-ps5.nix
    ../arch-secrets.nix
    ../arch-xdg-links.nix
    ../apps/arch-thunderbird-theme.nix
    ../services/arch-sunshine.nix
    ../apps/arch-zen.nix
    ../idea-plugins.nix
  ];

  dotfiles.protectStowFiles = true;
  dotfiles.editableDesktop = true;
  dotfiles.yazi.portproton = true;
  dotfiles.nvim.standalone = true;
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
