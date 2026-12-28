# Belongs to the PC, not to Arch: import it from its NixOS profile as well.
{
  xdg.configFile."wireplumber/wireplumber.conf.d/60-pc-devices.conf".source =
    ../../../../configs/wireplumber/.config/wireplumber/wireplumber.conf.d/60-pc-devices.conf;
}
