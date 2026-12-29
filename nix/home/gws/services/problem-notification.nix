{
  config,
  lib,
  pkgs,
  ...
}:
let
  handler = "dotfiles-failure@";
  script = [
    "${pkgs.python3}/bin/python3"
    "${./problem-notification.py}"
  ];
  # systemd comes from the system on both machines.
  environment = [
    "PATH=${
      lib.makeBinPath [
        pkgs.foot
        pkgs.glib
        pkgs.libnotify
      ]
    }:/run/current-system/sw/bin:/usr/bin"
  ];
  notifyOnFailure = lib.mapAttrs (
    name: unit:
    # The handler must not start itself.
    if name == handler then
      unit
    else
      unit
      // {
        Unit = unit.Unit // {
          OnFailure = lib.toList (unit.Unit.OnFailure or [ ]) ++ [ "${handler}%n.service" ];
        };
      }
  );
in
{
  options = {
    # Every unit from Home Manager passes through here, so new ones are included.
    systemd.user.services = lib.mkOption { apply = notifyOnFailure; };
    systemd.user.timers = lib.mkOption { apply = notifyOnFailure; };

    dotfiles.problemNotification.ignoredDisks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "WALRAM 480GB" ];
      description = "Models of disks that send no notifications, as `lsblk -o MODEL` shows them.";
    };
  };

  config.systemd.user = {
    services.${handler} = {
      Unit = {
        Description = "Notify about the failure of %i";
        StartLimitIntervalSec = 0;
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${lib.escapeShellArgs script} failed %i";
        Environment = environment;
      };
    };
    services.dotfiles-problems = {
      Unit = {
        Description = "Check the disks and the free space";
        After = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = lib.escapeShellArgs (
          script
          ++ [ "check" ]
          ++ map (model: "--ignore-disk=${model}") config.dotfiles.problemNotification.ignoredDisks
        );
        Environment = environment;
      };
      # After login, it shows the problems found without a desktop.
      Install.WantedBy = [ "graphical-session.target" ];
    };
    timers.dotfiles-problems = {
      Unit.Description = "Check the free space hourly and the disks daily";
      Timer = {
        OnCalendar = "hourly";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
