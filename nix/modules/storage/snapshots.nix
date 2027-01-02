{ pkgs, ... }:
{
  systemd.tmpfiles.rules = [ "d /.snapshots 0700 root root -" ];
  systemd.timers.home-snapshots = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };
  systemd.services.home-snapshots = {
    unitConfig.RequiresMountsFor = [
      "/home"
      "/.snapshots"
    ];
    path = [
      pkgs.btrfs-progs
      pkgs.util-linux
      pkgs.coreutils
    ];
    serviceConfig.Type = "oneshot";
    script = builtins.readFile ./snapshots.sh;
  };
}
