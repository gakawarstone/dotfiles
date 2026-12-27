{ pkgs, ... }:
{
  home.packages = with pkgs; [
    zed-editor
    feh
    gtk3
    xdg-utils
    zathura
    kdePackages.okular
    klartext
    tgsend
  ];
}
