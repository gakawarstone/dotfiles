{ pkgs, ... }:
{
  home.packages = with pkgs; [
    stud-gk
    fastfetch
    telegram-desktop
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
