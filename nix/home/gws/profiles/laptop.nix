{ ... }:
{
  imports = [
    ./common.nix
    ../apps/thunderbird.nix
    ../packages.nix
    ../development.nix
    ../fish.nix
    ../services/energy-meter.nix
    ../ssh.nix
    ../desktop/laptop-commands.nix
    ../services/activitywatch.nix
  ];

  dotfiles.defaultApps.profile = "laptop";
  dotfiles.idle.suspendOnBattery = true;
  home.stateVersion = "26.05";
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
