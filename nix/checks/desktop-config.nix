{
  pkgs,
  hosts,
  homes,
}:
let
  arch = homes."gws@arch".config;
  laptop = hosts.gklaptop.config.home-manager.users.gws;
  gkpc = hosts.gkpc.config.home-manager.users.gws;
  check =
    profile: browser: pdf:
    let
      current = "${profile.xdg.stateHome}/dotfiles-theme/current";
      mime = profile.xdg.configFile."mimeapps.list".source;
      hypr = profile.xdg.configFile.hypr.source;
      shell = profile.xdg.configFile.quickshell.source;
    in
    assert profile.xdg.dataFile."applications/chatgpt-web.desktop".enable;
    assert profile.xdg.dataFile."applications/chatgpt-your-dot.desktop".enable;
    assert profile.xdg.dataFile."applications/tldraw-web.desktop".enable;
    ''
      sed -n '/^\[Default Applications\]$/,/^\[/p' ${mime} > defaults
      grep -Fxq 'x-scheme-handler/https=${browser}' defaults
      grep -Fxq 'application/pdf=${pdf}' defaults
      grep -Fxq 'video/mp4=mpv.desktop' defaults
      grep -Fxq 'audio/mpeg=com.github.neithern.g4music.desktop' defaults
      for scheme in tg ton tonsite; do
        grep -Fxq "x-scheme-handler/$scheme=dotfiles-telegram.desktop" defaults
      done
      for type in x-scheme-handler/mailto message/rfc822; do
        grep -Fxq "$type=io.github.billsecond.mailcraft.desktop" defaults
      done
      grep -Fxq 'x-scheme-handler/mid=dotfiles-thunderbird.desktop' defaults
      if grep -Eq 'userapp-Thunderbird|org[.]telegram[.]desktop[.]_' ${mime}; then exit 1; fi
      test "$(readlink ${hypr}/theme.conf)" = "${current}/theme.conf"
      test "$(readlink ${hypr}/hyprpaper.conf)" = "${current}/hyprpaper.conf"
      test "$(readlink ${shell}/Theme.qml)" = "${current}/Theme.qml"
      test -s ${profile.xdg.configFile."wireplumber/wireplumber.conf.d/50-bluetooth.conf".source}
      grep -Fxq '  before_sleep_cmd=lock' ${hypr}/hypridle.conf
      test "$(readlink ${profile.xdg.configFile."foot/theme.ini".source})" = "${current}/foot.ini"
      test "$(readlink ${profile.xdg.configFile."gtk-4.0/gtk.css".source})" = "${current}/gtk.css"
    '';
  editable = arch.xdg.configFile.quickshell.source;
  snapshot = laptop.xdg.configFile.quickshell.source;
  pcAudio = "wireplumber/wireplumber.conf.d/60-pc-devices.conf";
in
pkgs.runCommand "desktop-config" { } ''
  test "${pkgs.lib.boolToString arch.xdg.dataFile."applications/mimeapps.list".enable}" = false
  ${check arch "zen-browser.desktop" "okularApplication_pdf.desktop"}
  ${check gkpc "zen-browser.desktop" "okularApplication_pdf.desktop"}
  ${check laptop "helium.desktop" "org.pwmt.zathura.desktop"}
  # The PC must never suspend itself: containers and agents run on it.
  if grep -Fq suspend ${arch.xdg.configFile.hypr.source}/hypridle.conf; then exit 1; fi
  if grep -Fq suspend ${gkpc.xdg.configFile.hypr.source}/hypridle.conf; then exit 1; fi
  grep -Fq suspend-on-battery ${laptop.xdg.configFile.hypr.source}/hypridle.conf
  # Without a microphone of its own, the laptop needs the headset mode in calls.
  test -s ${arch.xdg.configFile.${pcAudio}.source}
  test -s ${gkpc.xdg.configFile.${pcAudio}.source}
  test "${pkgs.lib.boolToString (laptop.xdg.configFile ? ${pcAudio})}" = false
  test "$(readlink ${editable}/shell.qml)" = "${arch.home.homeDirectory}/dotfiles/configs/quickshell/.config/quickshell/shell.qml"
  for app in dictation kaufland parcels; do
    test "$(readlink ${editable}/$app/Theme.qml)" = "$(readlink ${editable}/Theme.qml)"
  done
  for file in shell.qml EnergyMeter.qml ScreenTime.qml scripts/screen-time.py services/UsageStatus.qml; do
    test -s "${snapshot}/$file"
  done
  for palette in ${laptop.xdg.stateFile."dotfiles-theme/mocha".source} ${
    laptop.xdg.stateFile."dotfiles-theme/latte".source
  }; do
    for file in theme.conf hyprpaper.conf swaylock.conf Theme.qml gtk.css foot.ini; do
      test -s "$palette/$file"
    done
    lock_image=$(sed -n 's/^image=//p' "$palette/swaylock.conf")
    [[ $lock_image == /nix/store/* ]]
    test -s "$lock_image"
  done
  touch "$out"
''
