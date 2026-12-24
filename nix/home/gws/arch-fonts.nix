{ pkgs, ... }:
{
  fonts.fontconfig = {
    enable = true;
    # Arch's noto-fonts, kept for rare scripts, would otherwise become the default.
    defaultFonts = {
      sansSerif = [ "DejaVu Sans" ];
      serif = [ "DejaVu Serif" ];
      monospace = [ "DejaVu Sans Mono" ];
    };
  };
  home.packages = import ../../font-packages.nix pkgs;
}
