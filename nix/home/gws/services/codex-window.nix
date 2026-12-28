{ pkgs, ... }:
{
  # The Codex limit is shared by the account, so only one machine runs this.
  systemd.user = {
    services.codex-window = {
      Unit.Description = "Start the five-hour Codex window when none is running";
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.python3}/bin/python3 ${./codex-window.py}";
        # Not the auto-updating launcher: systemd would stop its background
        # update as soon as the script ends.
        Environment = [ "PATH=${pkgs.codex-bin}/bin" ];
        TimeoutStartSec = "15min";
        # Codex sees its own directory and nothing else of the home directory.
        ProtectHome = "tmpfs";
        BindPaths = [ "%h/.codex" ];
        StateDirectory = "codex-window";
        ProtectSystem = "strict";
        PrivateTmp = true;
        NoNewPrivileges = true;
      };
    };
    timers.codex-window = {
      Unit.Description = "Check the five-hour Codex window every 10 minutes";
      Timer = {
        OnCalendar = "*:0/10";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
