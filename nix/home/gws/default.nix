{ ... }:
{
  imports = [
    ./common.nix
    ./thunderbird.nix
    ./packages.nix
    ./development.nix
    ./editor.nix
    ./fish.nix
    ./laptop-desktop-config.nix
    ./energy-meter.nix
    ./git.nix
    ./ssh.nix
    ./desktop.nix
    ./activitywatch.nix
  ];

  home.stateVersion = "26.05";
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
