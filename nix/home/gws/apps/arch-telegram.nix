{ lib, pkgs, ... }:
let
  telegram = lib.getExe pkgs.telegram-desktop;
  files = {
    ".local/bin/Telegram".source = telegram;
    ".local/bin/telegram-desktop".source = telegram;
  };
in
{
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;

  # A second installation can overwrite the same tdata even via D-Bus.
  home.activation.checkTelegram = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.python3}/bin/python3 ${../../../../scripts/check-telegram.py} --version ${pkgs.telegram-desktop.version}
  '';
}
