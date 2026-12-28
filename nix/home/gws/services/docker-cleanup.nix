{
  systemd.user = {
    services.docker-cleanup = {
      Unit = {
        Description = "Remove unused Docker containers, images, networks and build cache";
        ConditionPathExists = "/run/docker.sock";
      };
      Service = {
        Type = "oneshot";
        # Never add --volumes: data in volumes cannot be built or pulled again.
        ExecStart = "/usr/bin/env docker system prune --all --force";
        Environment = [
          # The docker client comes from the system on both machines.
          "PATH=/run/current-system/sw/bin:/usr/bin"
          # Never follow a Docker context to another machine.
          "DOCKER_HOST=unix:///run/docker.sock"
        ];
      };
    };
    timers.docker-cleanup = {
      Unit.Description = "Remove unused Docker data weekly";
      Timer = {
        OnCalendar = "weekly";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
