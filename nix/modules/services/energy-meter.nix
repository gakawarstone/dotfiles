{ pkgs, ... }:
{
  # Only package-level RAPL energy is exposed to wheel for the user sampler.
  # AMD processors use the intel-rapl name as well.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="powercap", KERNEL=="intel-rapl:*", ATTR{name}=="package-*", RUN+="${pkgs.coreutils}/bin/chgrp wheel /sys%p/energy_uj", RUN+="${pkgs.coreutils}/bin/chmod 0440 /sys%p/energy_uj"
  '';
}
