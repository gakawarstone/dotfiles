# The parts of the work PC that evaluation cannot verify and that differ from
# the laptop. The complete system takes 37 GiB, too much for a CI runner.
{ pkgs, hosts }:
let
  inherit (hosts.gkpc) config;
  etc = name: config.environment.etc.${name}.source;
in
pkgs.runCommand "gkpc-system" { nativeBuildInputs = [ pkgs.kmod ]; } ''
  # The NVIDIA and v4l2loopback modules must compile for the current kernel.
  modules=${config.system.modulesTree}
  version=${config.boot.kernelPackages.kernel.modDirVersion}
  for module in nvidia nvidia-drm nvidia-modeset nvidia-uvm v4l2loopback kvm-amd igc mt7921e i2c-dev; do
    modinfo -b "$modules" -k "$version" -n "$module"
  done
  test "$(modinfo -b "$modules" -k "$version" -F version nvidia)" = ${config.hardware.nvidia.package.version}
  test -s ${config.system.build.initialRamdisk}/${config.system.boot.loader.initrdFile}
  test "$(stat -Lc %s ${config.system.build.kernel}/${config.system.boot.loader.kernelFile})" -gt 1000000

  # Settings that Arch keeps in /etc by hand.
  grep -Eq '^options nvidia.drm .*modeset=1' ${etc "modprobe.d/nixos.conf"}
  for interface in eno1 wlp8s0; do
    grep -Fxq "net.ipv4.conf.$interface.arp_ignore=1" ${etc "sysctl.d/60-nixos.conf"}
    grep -Fxq "net.ipv4.conf.$interface.arp_announce=2" ${etc "sysctl.d/60-nixos.conf"}
  done
  grep -Fq 'chgrp wheel /sys%p/energy_uj' ${etc "udev/rules.d"}/99-local.rules
  touch "$out"
''
