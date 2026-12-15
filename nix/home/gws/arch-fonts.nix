{ pkgs, ... }:
{
  fonts.fontconfig.enable = true;
  home.packages = import ../../font-packages.nix pkgs;
}
