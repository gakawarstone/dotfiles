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

  # These only change the PC.
  dotfiles.outdatedNotification.ignoredPaths = [
    "nix/hosts/vm/**"
    "nix/home/gws/**/arch-*.nix"
    "nix/home/gws/profiles/arch.nix"
    "scripts/*arch*"
  ];
  dotfiles.defaultApps.profile = "laptop";
  dotfiles.idle.suspendOnBattery = true;
  home.stateVersion = "26.05";
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
