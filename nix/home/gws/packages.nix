{ pkgs, ... }:
{
  home.packages = with pkgs; [
    zed-editor
    gtk3
    xdg-utils
    kdePackages.okular
    klartext
    tgsend
  ];
}
