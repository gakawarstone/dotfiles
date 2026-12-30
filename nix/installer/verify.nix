{
  config,
  lib,
  pkgs,
  ...
}:
let
  disk = config.disko.devices.disk.system;
  volumes = disk.content.partitions.root.content.content.subvolumes;
in
{
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "verify";
      runtimeInputs = with pkgs; [
        btrfs-progs
        cryptsetup
        util-linux
      ];
      text = ''
        disk=${lib.escapeShellArg disk.device}
        volumes=(${lib.escapeShellArgs (lib.mapAttrsToList (name: v: "${name}:${v.mountpoint}") volumes)})
      ''
      + builtins.readFile ./verify.sh;
    })
  ];
  systemd.tmpfiles.rules = [
    "d /home/gws 0700 gws users -"
    "d /home/gws/.cache 0700 gws users -"
    "d /swap 0700 root root -"
  ];
}
