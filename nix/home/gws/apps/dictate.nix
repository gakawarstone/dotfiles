# Offline dictation. Hyprland owns its shortcuts, and Quickshell its settings window.
{ config, pkgs, ... }:
{
  home.packages = [ pkgs.dictate ];

  # The launcher lists it only here, since the laptop has no dictation.
  xdg.desktopEntries.dictation = {
    name = "Dictation";
    comment = "Choose the speech recognition model";
    exec = "${config.xdg.configHome}/quickshell/dictation/launch.sh";
    icon = "audio-input-microphone";
    categories = [ "Settings" ];
  };
}
