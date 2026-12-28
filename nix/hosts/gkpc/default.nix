# The work PC. It still runs Arch with the gws@arch profile. This configuration
# is built and tested, but not installed yet: docs/nixos-pc-migration.md.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./hardware.nix
    ./network.nix
    ../../profiles/workstation.nix
    ../../home/gws/nixos.nix
    ../../modules/services/energy-meter.nix
    ../../modules/desktop/hyprland.nix
  ];

  home-manager.users.gws = import ../../home/gws/profiles/gkpc.nix;
  # PortProton runs Wine and helpers that expect the usual library paths.
  home-manager.sharedModules = [
    { dotfiles.portProton.runner = [ (lib.getExe config.programs.steam.package.run) ]; }
  ];

  users.users.gws = {
    uid = 1000;
    # User services such as sops and the Docker cleanup run without a login.
    linger = true;
    extraGroups = [
      "docker"
      "i2c"
    ];
  };

  virtualisation.docker = {
    enable = true;
    daemon.settings = {
      log-driver = "json-file";
      log-opts = {
        max-size = "10m";
        max-file = "3";
      };
      # The default pools run out after about 30 Compose networks.
      default-address-pools = [
        {
          base = "10.0.0.0/8";
          size = 24;
        }
      ];
    };
  };

  # Chiaki for the PS5 is a Flatpak of the user.
  services.flatpak.enable = true;
  services.cron.enable = true;
  # Launchers in bins/ and configs/ps5-pro call these programs by the paths of
  # Arch. envfs would provide all of /usr/bin, but fails for programs that fish
  # starts.
  systemd.tmpfiles.rules = lib.mapAttrsToList (path: target: "L+ ${path} - - - - ${target}") {
    "/bin/bash" = lib.getExe pkgs.bash;
    "/usr/bin/bash" = lib.getExe pkgs.bash;
    "/usr/bin/flatpak" = "/run/current-system/sw/bin/flatpak";
    "/usr/bin/notify-send" = "/run/current-system/sw/bin/notify-send";
    "/usr/bin/python3" = "/etc/profiles/per-user/gws/bin/python3";
    "/usr/bin/quickshell" = "/run/current-system/sw/bin/quickshell";
    "/usr/bin/secret-tool" = "${pkgs.libsecret}/bin/secret-tool";
  };

  programs.steam.enable = true;
  programs.gamescope.enable = true;

  environment.systemPackages = with pkgs; [
    ddcutil
    docker-compose
    gparted
    rsync
    vulkan-tools
  ];

  # Zen reads its policies from here.
  environment.etc."zen/policies/policies.json".source = ../../../configs/zen/policies.json;

  # Keep this at the NixOS release used for the target's first installation.
  system.stateVersion = "26.05";
}
