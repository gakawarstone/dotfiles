{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dotfiles.idle;
  powerOff = "hyprctl eval 'hl.dispatch(hl.dsp.dpms({ action = \"off\" }))'";

  resume = "hyprctl eval 'require(\"ipad-idle\").resume()'";

  # The same pattern as in bins/lock, which explains the second name.
  isLocked = "pgrep -x 'swaylock|[.]swaylock-wrapp' >/dev/null";

  # A film or a game holds back the first rule. The second one ignores them and
  # acts on a locked screen, for example when a paused game stays behind it.
  # It also ends only on real input, not when a window opens.
  afterLock = timeout: start: stop: [
    {
      inherit timeout;
      on-timeout = start;
    }
    {
      inherit timeout;
      ignore_inhibit = true;
      on-timeout = "${isLocked} && ${start}";
      on-resume = stop;
    }
  ];

  # The charger can be unplugged later, so wait for that instead of giving up.
  # Input stops the service. Without a locked screen, somebody is there.
  suspendOnBattery = pkgs.writeShellScript "suspend-on-battery" ''
    while ${pkgs.systemd}/bin/systemd-ac-power; do
      ${pkgs.coreutils}/bin/sleep 60
      ${pkgs.procps}/bin/${isLocked} || exit 0
    done
    exec ${pkgs.systemd}/bin/systemctl suspend
  '';
in
{
  options.dotfiles.idle = {
    suspendOnBattery = lib.mkEnableOption "suspend after 20 idle minutes on battery power";
    configFile = lib.mkOption {
      type = lib.types.path;
      readOnly = true;
      description = "Generated hypridle.conf. The hypr directory links to it.";
    };
  };

  config = {
    dotfiles.idle.configFile = pkgs.writeText "hypridle.conf" (
      lib.hm.generators.toHyprconf {
        attrs = {
          general = {
            lock_cmd = "lock";
            before_sleep_cmd = "lock";
            after_sleep_cmd = resume;
            # Delay suspend until the compositor confirms the lock.
            inhibit_sleep = 3;
          };
          listener = [
            {
              timeout = 10 * 60;
              on-timeout = "lock";
            }
          ]
          ++ afterLock (15 * 60) powerOff resume
          ++ lib.optionals cfg.suspendOnBattery (
            afterLock (20 * 60) "systemctl --user start --no-block suspend-on-battery.service"
              "systemctl --user stop suspend-on-battery.service"
          );
        };
      }
    );

    home.packages = [ pkgs.hypridle ];

    systemd.user.services = {
      hypridle = {
        Unit = {
          Description = "Lock the screen and turn off the monitors when idle";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
          ConditionEnvironment = [
            "WAYLAND_DISPLAY"
            "HYPRLAND_INSTANCE_SIGNATURE"
          ];
          X-Restart-Triggers = [ "${cfg.configFile}" ];
        };
        Service = {
          # For lock and hyprctl. The two middle directories exist only on NixOS.
          Environment = "PATH=%h/.local/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin:/usr/bin";
          ExecStart = "${pkgs.hypridle}/bin/hypridle";
          Restart = "on-failure";
          RestartSec = 5;
          # The screen locker is a child of this service. Killing it with the
          # service would leave a locked session without a password prompt.
          KillMode = "process";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    }
    // lib.optionalAttrs cfg.suspendOnBattery {
      suspend-on-battery = {
        Unit.Description = "Suspend the idle laptop once it runs on battery";
        Service = {
          Type = "exec";
          ExecStart = "${suspendOnBattery}";
        };
      };
    };
  };
}
