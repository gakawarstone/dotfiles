{ lib, modulesPath, ... }:
let
  device = "/dev/disk/by-id/nvme-eui.6479a75210903729";
in
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "nvme"
    "usb_storage"
    "sd_mod"
  ];
  boot.kernelModules = [ "kvm-intel" ];
  hardware.cpu.intel.updateMicrocode = true;
  disko.devices = import ../../modules/storage/layout.nix {
    inherit device;
    swapSize = "20G";
    user = "gws";
  };

  # The existing ESP and Arch partition lack disko's GPT labels.
  fileSystems."/boot".device = lib.mkForce "${device}-part1";
  boot.initrd.luks.devices.cryptroot.device = lib.mkForce "${device}-part2";
  services.fstrim.enable = true;
  boot.initrd.systemd.enable = true;
}
