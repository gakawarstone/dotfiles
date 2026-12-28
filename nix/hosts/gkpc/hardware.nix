{ config, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.systemd-boot = {
    enable = true;
    # Each kernel and initrd stays on the boot partition while an entry uses it.
    configurationLimit = 10;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  # For the webcam command, which loads the module itself.
  boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];

  # RTX 4070 SUPER. The open kernel module is the one Arch uses, too.
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    open = true;
    # Sets nvidia-drm.modeset=1, which Wayland needs.
    modesetting.enable = true;
  };
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  # Gives PipeWire and the portal realtime priority, as on Arch.
  security.rtkit.enable = true;
  services.upower.enable = true;
  services.fstrim.enable = true;

  # The PS5 launcher switches the input of the LG monitor over DDC/CI.
  hardware.i2c.enable = true;
}
