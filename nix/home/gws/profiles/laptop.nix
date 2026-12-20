{ ... }:
{
  imports = [
    ./common.nix
    ../apps/thunderbird.nix
    ../packages.nix
    ../development.nix
    ../editor.nix
    ../fish.nix
    ../services/energy-meter.nix
    ../git.nix
    ../ssh.nix
    ../desktop/laptop-commands.nix
    ../services/activitywatch.nix
  ];

  dotfiles.defaultApps.profile = "laptop";
  home.stateVersion = "26.05";
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
