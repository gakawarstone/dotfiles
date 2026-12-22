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
  # Freezes the screen for bins/screen.
  home.packages = [ pkgs.hyprpicker ];
  dotfiles.protectedFiles = builtins.attrNames files;
}
