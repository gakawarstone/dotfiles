{
  inputs,
  pkgs,
  system,
}:
let
  device = "/dev/disk/by-id/virtio-migration";
  # Only the test systems include this service and disposable LUKS credential.
  driver = script: {
    systemd.services."serial-getty@ttyS0".enable = false;
    environment.systemPackages = [ pkgs.btrfs-progs ];
    boot.kernelParams = [ "console=ttyS0" ];
    systemd.services.exercise = {
      wantedBy = [ "multi-user.target" ];
      after = [
        "local-fs.target"
        "systemd-udev-settle.service"
      ];
      serviceConfig.Type = "oneshot";
      serviceConfig.TimeoutStartSec = "10min";
      script = ''
        exec >/dev/ttyS0 2>&1
        export PATH=/run/current-system/sw/bin:$PATH
        trap 'echo FAILED-$LINENO; systemctl poweroff' ERR
        set -exuo pipefail
        export HOME=/root
        udevadm settle
        ${script}
        sync
        systemctl poweroff
      '';
    };
  };
  base = {
    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.graceful = true;
    boot.loader.timeout = 1;
    boot.initrd.availableKernelModules = [
      "virtio_pci"
      "virtio_blk"
    ];
    system.stateVersion = "26.05";
    users.users.gws.isNormalUser = true;
  };
  old = inputs.nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      base
      {
        fileSystems."/" = {
          device = "${device}-part3";
          fsType = "ext4";
        };
        fileSystems."/boot" = {
          device = "${device}-part1";
          fsType = "vfat";
        };
      }
      (driver ''
        test "$(cat /home/gws/data)" = original
        test "$(findmnt -no FSTYPE /)" = ext4
        echo PASS-rollback
      '')
    ];
  };
  target = inputs.nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      base
      inputs.disko.nixosModules.disko
      ./verify.nix
      ../modules/storage/snapshots.nix
      ({ lib, ... }: {
        disko.devices = import ../modules/storage/layout.nix {
          inherit device;
          user = "gws";
          swapSize = "256M";
        };
        boot.initrd.systemd.enable = true;
        boot.initrd.luks.devices.cryptroot = {
          device = lib.mkForce "${device}-part2";
          keyFile = "/test-key";
        };
        boot.initrd.systemd.contents."/test-key".source = pkgs.writeText "test-key" "disposable";
        fileSystems."/boot".device = lib.mkForce "${device}-part1";
        environment.etc."dotfiles/full-disk".text = "test";
      })
      (driver ''
        if test ! -e /var/lib/full-disk-start; then
          verify
          test -s /etc/ssh/ssh_host_ed25519_key
          test "$(stat -c %U /home/gws/.cache)" = gws
          echo PASS-fresh
        elif test ! -b ${device}-part3; then
          verify
          test "$(df -B1 --output=size / | tail -1)" -gt 19000000000
          test "$(cat /home/gws/data)" = original
          echo PASS-expanded
        elif test -f /var/lib/full-disk-verified; then
          echo PASS-return
        else
          for day in {01..08}; do btrfs subvolume snapshot -r /home "/.snapshots/home-daily-2000-01-$day"; done
          systemctl start home-snapshots
          test "$(find /.snapshots -maxdepth 1 -name 'home-daily-*' | wc -l)" = 7
          cmp /home/gws/data "/.snapshots/home-daily-$(date +%F)/gws/data"
          test ! -e "/.snapshots/home-daily-$(date +%F)/gws/.cache/ignored"
          /run/current-system/bin/switch-to-configuration boot
          echo VERIFIED | verify
          bootctl set-oneshot rollback.conf
          echo PASS-new
        fi
      '')
    ];
  };
  live = inputs.nixpkgs.lib.nixosSystem {
    inherit system;
    specialArgs = {
      target = target.config;
      trialDays = 0;
    };
    modules = [
      ./.
      ({ lib, ... }: {
        boot.loader.timeout = lib.mkForce 1;
        isoImage.forceTextMode = true;
        hardware.enableAllHardware = lib.mkForce false;
        boot.initrd.availableKernelModules = [
          "virtio_pci"
          "virtio_blk"
          "ata_piix"
          "sr_mod"
          "ahci"
        ];
        environment.systemPackages = with pkgs; [
          gptfdisk
          dosfstools
          e2fsprogs
          openssh
        ];
      })
      (driver ''
        disk=${device}
        if grep -qw fresh_install /proc/cmdline; then
          mkfs.ext4 /dev/vdb
          mount -t ext4 --mkdir /dev/vdb /backup
          ssh-keygen -q -N "" -t ed25519 -f /backup/ssh_host_ed25519_key
          printf 'virtio-migration\ndisposable\ndisposable\ndisposable\nspare\nspare\nExample123!\nExample123!\n' | full-disk install
          umount /backup
          echo PASS-install
        elif test -b "$disk-part3"; then
          echo spare | full-disk recover
          test "$(cat /mnt/home/gws/data)" = original
          umount -R /mnt
          cryptsetup close cryptroot
          printf 'virtio-migration\ndisposable\ndisposable\n' | full-disk finalize
          echo PASS-finalize
        else
          test ! -b "$disk-part1"
          sgdisk -n 1:0:+1G -t 1:ef00 -n 2:0:+14G -n 3:0:0 "$disk"
          udevadm settle
          mkfs.vfat -i 5B61490E "$disk-part1"
          mkfs.ext4 "$disk-part2"
          mkfs.ext4 -U e56dbcb6-86aa-44c6-9adb-fd00eb92ed68 "$disk-part3"
          udevadm settle
          mount -t ext4 --mkdir "$disk-part3" /mnt
          mount -t vfat --mkdir "$disk-part1" /mnt/boot
          nixos-install --system ${old.config.system.build.toplevel} --no-root-passwd --no-channel-copy --substituters ""
          mkdir -p /mnt/home/gws/.cache /mnt/etc/ssh
          echo original >/mnt/home/gws/data
          touch /mnt/home/gws/.cache/ignored
          ssh-keygen -q -N "" -t ed25519 -f /mnt/etc/ssh/ssh_host_ed25519_key
          umount -R /mnt
          mkfs.ext4 /dev/vdb
          mount -t ext4 --mkdir /dev/vdb /backup
          export RESTIC_PASSWORD=temporary
          full-disk backup
          umount /backup
          before=$(sfdisk -d "$disk"; blkid -p "$disk-part2")
          if echo wrong | full-disk migrate; then exit 1; fi
          test "$before" = "$(sfdisk -d "$disk"; blkid -p "$disk-part2")"
          printf 'virtio-migration\ndisposable\ndisposable\nspare\nspare\n' | full-disk migrate
          echo PASS-migrated
        fi
      '')
    ];
  };
in
pkgs.runCommand "offline-migration"
  {
    requiredSystemFeatures = [ "kvm" ];
    nativeBuildInputs = [ pkgs.qemu_kvm ];
  }
  ''
    truncate -s 20G disk
    truncate -s 6G backup
    cp ${pkgs.OVMF.fd}/FV/OVMF_VARS.fd vars
    chmod +w vars
    for phase in install fresh migrated new rollback return finalize expanded; do
      media=()
      flags=""
      if [[ $phase == install ]]; then flags=fresh_install; fi
      if [[ $phase == migrated ]]; then
        truncate -s 0 disk backup
        truncate -s 20G disk
        truncate -s 6G backup
      fi
      if [[ $phase == install || $phase == migrated || $phase == finalize ]]; then
        cp ${pkgs.OVMF.fd}/FV/OVMF_VARS.fd vars
        iso=(${live.config.system.build.isoImage}/iso/*.iso)
        live=${live.config.system.build.toplevel}
        media=(-drive "if=virtio,format=raw,readonly=on,file=$iso"
          -kernel "$live/kernel" -initrd "$live/initrd" -append "init=$live/init $flags $(cat "$live/kernel-params")")
      fi
      timeout 600 qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 4096 -nic none -display none -serial stdio -no-reboot \
        -drive if=pflash,format=raw,readonly=on,file=${pkgs.OVMF.fd}/FV/OVMF_CODE.fd \
        -drive if=pflash,format=raw,file=vars -drive if=none,id=d,file=disk,format=raw \
        -device virtio-blk-pci,drive=d,serial=migration -drive if=virtio,file=backup,format=raw "''${media[@]}" | tee log
      grep -q "^PASS-$phase" log
    done
    touch "$out"
  ''
