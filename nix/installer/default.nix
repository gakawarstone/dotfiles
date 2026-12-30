{
  pkgs,
  lib,
  modulesPath,
  target,
  trialDays,
  ...
}:
let
  disk = target.disko.devices.disk.system;
  volumes = disk.content.partitions.root.content.content.subvolumes;
  installer = pkgs.writeShellApplication {
    name = "full-disk";
    runtimeInputs = with pkgs; [
      btrfs-progs
      cryptsetup
      e2fsprogs
      gptfdisk
      gum
      jq
      openssh
      restic
      rsync
      util-linux
    ];
    text = ''
      disk=${lib.escapeShellArg disk.device}
      system=${target.system.build.toplevel}
      partition=${target.system.build.diskoScript}
      swapSize=${volumes."@swap".swap.swapfile.size}
      trialDays=${toString trialDays}
      volumes=(${
        lib.escapeShellArgs (
          map (v: "${v.name}:${v.mountpoint}") (
            lib.sort (a: b: a.mountpoint < b.mountpoint) (lib.attrValues volumes)
          )
        )
      })
    ''
    + builtins.readFile ./full-disk.sh;
  };
in
{
  imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];
  isoImage.squashfsCompression = "zstd -Xcompression-level 3";
  environment.systemPackages = [
    installer
    pkgs.restic
  ];
  environment.etc."full-disk.md".source = ../docs/gklaptop-full-disk.md;
  services.getty.helpLine = lib.mkAfter "\nRun sudo full-disk for migration and recovery.";
}
