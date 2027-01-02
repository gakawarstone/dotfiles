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
      # An entry for the home directory disables a directory.
      for dir in DESKTOP= DOCUMENTS=/Documents DOWNLOAD=/Downloads MUSIC=/Music PICTURES=/Images \
        PROJECTS=/Projects PUBLICSHARE= TEMPLATES= VIDEOS=/Videos; do
        grep -Fxq "XDG_''${dir%%=*}_DIR=\"${profile.home.homeDirectory}''${dir#*=}\"" \
          ${profile.xdg.configFile."user-dirs.dirs".source}
      done
      # Otherwise xdg-user-dirs-update replaces the link at login.
      grep -Fxq enabled=False ${profile.xdg.configFile."user-dirs.conf".source}
    '';
  editable = arch.xdg.configFile.quickshell.source;
  snapshot = laptop.xdg.configFile.quickshell.source;
  ps5 =
    profile:
    let
      source = path: profile.home.file.${path}.source;
      checkout = "${profile.home.homeDirectory}/dotfiles";
      data = ".local/share";
    in
    ''
      test "$(readlink ${source ".local/bin/ps5-game"})" = "${checkout}/bins/ps5-game"
    ''
    +
      pkgs.lib.concatMapStrings
        (path: ''
          test "$(readlink ${source "${data}/${path}"})" = "${checkout}/configs/ps5-pro/${data}/${path}"
          test -f ${../../configs/ps5-pro/.local/share}/${path}
        '')
        (
          [
            "gta-vi-ps5/launch.py"
            "gta-vi-ps5/cloud.py"
            "gta-vi-ps5/LICENSE"
            "applications/ps5-games.desktop"
          ]
          ++ map (game: "applications/${game}-ps5.desktop") ps5Games
        )
    + pkgs.lib.concatMapStrings (game: ''
      test -s ${source "${data}/icons/hicolor/512x512/apps/${game}-ps5.png"}
      grep -Fxq 'Icon=${game}-ps5' ${../../configs/ps5-pro/.local/share/applications}/${game}-ps5.desktop
    '') ps5Games;
  ps5Games = [
    "gta-vi"
    "fc-27"
    "god-of-war-ragnarok"
    "astros-playroom"
  ];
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
  # The PS5 game shortcuts and covers come from Home Manager on the PC only.
  ${pkgs.lib.concatMapStrings ps5 [
    arch
    gkpc
  ]}
  test "${pkgs.lib.boolToString (laptop.home.file ? ".local/bin/ps5-game")}" = false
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
