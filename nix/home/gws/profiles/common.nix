{ pkgs, ... }:
let
  localsend = pkgs.localsend-catppuccin;
in
{
  imports = [
    ../lib/merged-settings.nix
    ../lib/protected-files.nix
    ../apps/configs.nix
    ../apps/mpv.nix
    ../apps/opencode.nix
    ../apps/pi.nix
    ../apps/yazi.nix
    ../cli-tools.nix
    ../editor.nix
    ../shared-skills.nix
    ../apps/claude.nix
    ../apps/codex.nix
    ../desktop
    ../desktop/audio.nix
    ../desktop/default-apps.nix
    ../desktop/gtk.nix
    ../desktop/user-dirs.nix
    ../helium-userstyles.nix
    ../languages.nix
    ../apps/ideavim.nix
    ../desktop/web-apps.nix
    ../fish.nix
    ../git.nix
    ../services/docker-cleanup.nix
    ../services/outdated-notification.nix
    ../services/problem-notification.nix
    ../services/worktree-cleanup.nix
  ];

  home.packages = [
    pkgs.bluetui
    pkgs.chiller
    pkgs.autoUpdating.claude-code
    pkgs.autoUpdating.t3code
    pkgs.feh
    pkgs.figcraft
    pkgs.gapless
    pkgs.helium
    pkgs.herdr-app
    # Started by the LanMouse widget in Quickshell.
    pkgs.lan-mouse
    pkgs.legcord
    pkgs.mailcraft
    pkgs.nautilus
    pkgs.pavucontrol
    pkgs.rar
    pkgs.spotifast
    pkgs.stud-gk
    pkgs.telegram-desktop
    pkgs.uxplay
    pkgs.zapfast
    pkgs.zathura
    localsend
  ];

  # Collects user generations on both machines. On NixOS, the system service in
  # modules/system/base.nix handles system generations.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # The session bus on Arch does not search the Nix profile for services.
  dbus.packages = [
    pkgs.gapless
    pkgs.nautilus
    pkgs.telegram-desktop
  ];

  xdg.dataFile."applications/localsend.desktop".source =
    "${localsend}/share/applications/localsend.desktop";

  xdg.dataFile."applications/telegram-catppuccin.desktop".source =
    ../../../../configs/xdg/.local/share/applications/telegram-catppuccin.desktop;
}
