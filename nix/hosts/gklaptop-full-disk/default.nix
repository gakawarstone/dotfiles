{ inputs, lib, ... }:
{
  imports = [
    ../gklaptop
    ./hardware-configuration.nix
    inputs.disko.nixosModules.disko
    ../../modules/storage/snapshots.nix
    ../../installer/verify.nix
  ];
  disabledModules = [ ../gklaptop/hardware-configuration.nix ];

  services.logind.settings.Login = {
    HandleLidSwitch = lib.mkForce "suspend-then-hibernate";
    HandleLidSwitchDocked = lib.mkForce "suspend-then-hibernate";
  };
  systemd.sleep.settings.Sleep.HibernateDelaySec = "1h";
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    priority = 100;
  };
  environment.etc."dotfiles/full-disk".text = "gklaptop-full-disk\n";
}
