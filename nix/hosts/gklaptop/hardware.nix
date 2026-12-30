{ pkgs, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.systemd-boot.enable = true;
  # bootctl 260 can exit with ESTALE when the installed loader is already current.
  boot.loader.systemd-boot.graceful = true;
  boot.loader.efi.canTouchEfiVariables = true;

  services = {
    blueman.enable = true;
    power-profiles-daemon.enable = true;
    upower.enable = true;
    # Only logind handles the lid, also with an external monitor. Hypridle locks
    # the screen first and suspends an idle session (home/gws/desktop/idle.nix).
    logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchDocked = "suspend";
    };
  };
  # VA-API video decoding on Iris Xe.
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # Clear a persisted rfkill software block before BlueZ starts.
  systemd.services.bluetooth-unblock = {
    description = "Unblock Bluetooth radio";
    requiredBy = [ "bluetooth.service" ];
    before = [ "bluetooth.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.util-linux}/bin/rfkill unblock bluetooth";
    };
  };
}
