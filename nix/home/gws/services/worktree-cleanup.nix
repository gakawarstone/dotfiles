{ lib, pkgs, ... }:
let
  # When false, the weekly run only reports.
  removeWorktrees = true;

  worktree-cleanup = pkgs.writeShellApplication {
    name = "worktree-cleanup";
    # The docker client comes from the system on both machines.
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
      pkgs.gh
      pkgs.git
    ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${./worktree-cleanup.py} "$@"
    '';
  };
in
{
  home.packages = [ worktree-cleanup ];

  systemd.user = {
    services.worktree-cleanup = {
      Unit = {
        Description = "Clean up merged T3 Code worktrees";
        ConditionPathExists = "%h/.t3/worktrees";
        # The timer can catch up before the network is there.
        StartLimitIntervalSec = "1d";
        StartLimitBurst = 3;
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${lib.getExe worktree-cleanup}${lib.optionalString removeWorktrees " --remove"}";
        Environment = [ "PATH=/run/current-system/sw/bin:/usr/bin" ];
        Restart = "on-failure";
        # Only the last failed attempt sends a notification.
        RestartMode = "direct";
        RestartSec = "30min";
        Nice = 19;
        IOSchedulingClass = "idle";
      };
    };
    timers.worktree-cleanup = {
      Unit.Description = "Clean up merged T3 Code worktrees weekly";
      Timer = {
        OnCalendar = "weekly";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
