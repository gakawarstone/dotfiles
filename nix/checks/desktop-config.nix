{
  pkgs,
  hosts,
  homes,
}:
let
  arch = homes."gws@arch".config;
  laptop = hosts.gklaptop.config.home-manager.users.gws;
  check =
    profile:
    let
      current = "${profile.xdg.stateHome}/dotfiles-theme/current";
      hypr = profile.xdg.configFile.hypr.source;
      shell = profile.xdg.configFile.quickshell.source;
    in
    ''
      test "$(readlink ${hypr}/theme.conf)" = "${current}/theme.conf"
      test "$(readlink ${hypr}/hyprpaper.conf)" = "${current}/hyprpaper.conf"
      test "$(readlink ${shell}/Theme.qml)" = "${current}/Theme.qml"
      test "$(readlink ${profile.xdg.configFile."foot/theme.ini".source})" = "${current}/foot.ini"
      test "$(readlink ${profile.xdg.configFile."gtk-4.0/gtk.css".source})" = "${current}/gtk.css"
    '';
  editable = arch.xdg.configFile.quickshell.source;
  snapshot = laptop.xdg.configFile.quickshell.source;
in
pkgs.runCommand "desktop-config" { } ''
  ${check arch}
  ${check laptop}
  test "$(readlink ${editable}/shell.qml)" = "${arch.home.homeDirectory}/dotfiles/configs/quickshell/.config/quickshell/shell.qml"
  for app in kaufland parcels; do
    test "$(readlink ${editable}/$app/Theme.qml)" = "$(readlink ${editable}/Theme.qml)"
  done
  for file in shell.qml EnergyMeter.qml ScreenTime.qml scripts/screen-time.py services/CodexStatus.qml; do
    test -s "${snapshot}/$file"
  done
  for palette in ${laptop.xdg.stateFile."dotfiles-theme/mocha".source} ${
    laptop.xdg.stateFile."dotfiles-theme/latte".source
  }; do
    for file in theme.conf hyprpaper.conf Theme.qml gtk.css foot.ini; do
      test -s "$palette/$file"
    done
  done
  touch "$out"
''
