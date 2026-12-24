{ pkgs, ... }:
let
  files = {
    ".local/bin/lock".source = ../../../../bins/lock;
    ".local/bin/screen".source = ../../../../bins/screen;
    ".local/bin/tgsend".source = ../../../../bins/tgsend;
    ".local/bin/webcam".source = ../../../../bins/webcam;
    ".local/bin/toggle_theme".source = ../../../../bins/toggle_theme;
    ".local/bin/sync_okular_theme".source = ../../../../scripts/sync_okular_theme.sh;
  };
in
{
  home.file = files;
  # The laptop gets these from modules/desktop/hyprland.nix. Add a program here only
  # if it neither needs the host's PAM nor passes Nix library paths to its children.
  home.packages = with pkgs; [
    foot
    grim
    hyprpicker
    libnotify
    playerctl
    slurp
    wl-clipboard
  ];
  dotfiles.protectedFiles = builtins.attrNames files;
}
