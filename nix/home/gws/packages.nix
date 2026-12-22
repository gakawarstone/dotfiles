{ pkgs, ... }:
{
  home.packages = with pkgs; [
    stud-gk
    fastfetch
    telegram-desktop
    zed-editor
    xh
    yazi
    feh
    gtk3
    xdg-utils
    zathura
    kdePackages.okular
    gkpager
    klartext
    chatgpt-linux
    tgsend
  ];
}
