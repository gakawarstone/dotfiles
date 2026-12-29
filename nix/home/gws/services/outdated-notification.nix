{
  config,
  lib,
  pkgs,
  ...
}:
let
  source = config.dotfiles.sourceInfo;
  ignoredPaths = config.dotfiles.outdatedNotification.ignoredPaths;
in
{
  options.dotfiles = {
    sourceInfo = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "The sourceInfo of this flake, with the commit it is built from.";
    };
    outdatedNotification.ignoredPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Git glob patterns. Changes to nothing but these files send no notification.";
    };
  };

  config = {
    # Read at run time. In the unit or a package, the commit would change them
    # with every build.
    xdg.dataFile."dotfiles/revision.json".text = builtins.toJSON {
      commit = source.rev or (lib.removeSuffix "-dirty" (source.dirtyRev or ""));
      dirty = source ? dirtyRev;
      date = source.lastModified or 0;
    };

    dotfiles.outdatedNotification.ignoredPaths = [
      ".github/**"
      ".tasks/**"
      "AGENTS.md"
      "docs/**"
      "legacy/**"
      "nix/checks/**"
      "nix/docs/**"
      "tests/**"
      "**/README.md"
      "**/readme.md"
    ];

    systemd.user = {
      services.dotfiles-outdated = {
        Unit = {
          Description = "Notify when the installed dotfiles are behind master";
          StartLimitIntervalSec = 0;
        };
        Service = {
          Type = "oneshot";
          ExecStart = lib.escapeShellArgs (
            [
              "${pkgs.python3}/bin/python3"
              "${./outdated-notification.py}"
              "check"
            ]
            ++ map (path: "--ignore=${path}") ignoredPaths
          );
          Environment = [
            # Nix, sudo and systemd come from the system on both machines. The
            # terminal with the update gets the same PATH.
            "PATH=${
              lib.makeBinPath [
                pkgs.foot
                pkgs.git
                pkgs.glib
                pkgs.gnumake
                pkgs.libnotify
                pkgs.ripgrep
              ]
            }:/run/wrappers/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:/usr/bin"
          ];
          # The network or Quickshell may not be there yet after waking up.
          Restart = "on-failure";
          # Being offline is no failure to notify about.
          RestartMode = "direct";
          RestartSec = "1min";
          RestartSteps = 5;
          RestartMaxDelaySec = "1h";
        };
      };
      timers.dotfiles-outdated = {
        Unit.Description = "Compare the installed dotfiles with master daily";
        Timer = {
          # A run missed while the machine slept or was off starts on wake-up.
          OnCalendar = "10:00";
          Persistent = true;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };
  };
}
