{
  config,
  lib,
  pkgs,
  ...
}:
let
  data = "${config.home.homeDirectory}/PortProton/data";
in
{
  # PortProton lives in ~/PortProton and updates itself. This only starts it.
  home.packages = [
    (pkgs.writeShellScriptBin "portproton" ''
      start=${data}/scripts/start.sh
      if [[ ! -f $start ]]; then
        printf 'PortProton is not installed in ~/PortProton.\n' >&2
        exit 1
      fi
      exec ${
        lib.escapeShellArgs (config.dotfiles.portProton.runner ++ [ "/usr/bin/env" ])
      } bash "$start" "$@"
    '')
  ];

  # PortProton's own setup uses the same name for this entry.
  xdg.desktopEntries.PortProton = {
    name = "PortProton";
    comment = "Установка и запуск Windows игр и программ";
    exec = "portproton %u";
    icon = "${data}/img/w.png";
    categories = [
      "Game"
      "Utility"
    ];
    mimeType = [
      "application/vnd.microsoft.portable-executable"
      "application/x-ms-dos-executable"
      "application/x-msdos-program"
      "application/x-msi"
      "application/x-wine-extension-msp"
      "text/win-bat"
      "x-scheme-handler/portproton"
    ];
  };
}
