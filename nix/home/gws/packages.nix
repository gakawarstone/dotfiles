{ pkgs, ... }:
{
  home.packages = with pkgs; [
    fastfetch
    zed-editor
    xh
    feh
    gtk3
    xdg-utils
    zathura
    kdePackages.okular
    klartext
    chatgpt-linux
    tgsend
  ];
}
