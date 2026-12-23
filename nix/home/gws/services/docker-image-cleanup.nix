{ pkgs, ... }:
let
  command = "${pkgs.python3}/bin/python3 ${./docker-image-cleanup.py}";
  service = description: action: {
    Unit = {
      Description = description;
      ConditionPathExists = "/run/docker.sock";
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${command} ${action}";
      Environment = [
        # The docker client comes from the system on both machines.
        "PATH=/run/current-system/sw/bin:/usr/bin"
        # Never follow a Docker context to another machine.
        "DOCKER_HOST=unix:///run/docker.sock"
      ];
    };
  };
  timer = description: calendar: {
    Unit.Description = description;
    Timer = {
      OnCalendar = calendar;
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
in
{
  systemd.user = {
    services = {
      docker-image-usage = service "Record which Docker images have containers" "track";
      docker-image-cleanup = service "Remove Docker images unused for 30 days" "clean";
    };
    timers = {
      docker-image-usage = timer "Record Docker image usage hourly" "hourly";
      docker-image-cleanup = timer "Remove unused Docker images weekly" "weekly";
    };
  };
}
