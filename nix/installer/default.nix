{
  pkgs,
  lib,
  modulesPath,
  target,
  trialDays,
  specialArgs,
  ...
}:
let
  source = specialArgs.installerSource or null;
  lite = source != null;
  edition = if lite then "lite" else "full";
  disk = target.disko.devices.disk.system;
  volumes = disk.content.partitions.root.content.content.subvolumes;
  installer = pkgs.writeShellApplication {
    name = "full-disk";
    runtimeInputs = with pkgs; [
      btrfs-progs
      curl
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
      system=${lib.optionalString (!lite) (toString target.system.build.toplevel)}
      flake=${lib.optionalString lite "path:${source}"}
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
  image.baseName = lib.mkForce "gklaptop-${edition}";
  nix.settings = lib.mkIf lite {
    inherit (target.nix.settings) substituters trusted-public-keys;
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };
  # font.download rejects automated downloads. nixos-install uses the live store as a cache.
  isoImage.storeContents = lib.optional lite specialArgs.installerFont;
  isoImage.squashfsCompression = "zstd -Xcompression-level 3";
  environment.systemPackages = [
    installer
    pkgs.restic
  ];
  environment.etc."full-disk.md".source = ../docs/gklaptop-full-disk.md;
  services.getty.helpLine = lib.mkAfter "\ngklaptop ${edition} - Run sudo full-disk for migration and recovery.";
}
