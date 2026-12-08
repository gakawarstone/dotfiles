{
  config,
  lib,
  pkgs,
  ...
}:
let
  hypr = ../../../configs/hyprland/.config/hypr;
  quickshell = ../../../configs/quickshell/.config/quickshell;
  foot = ../../../configs/foot/.config/foot;
  screenTime = ../../../packages/screen-time;
  editableConfigRoot = "${config.home.homeDirectory}/dotfiles/configs";
  state = "${config.xdg.stateHome}/dotfiles-theme";
  # Only this selector is mutable. Home Manager supplies both palette directories.
  current = "${state}/current";
  legacyTheme = "${config.home.homeDirectory}/dotfiles/configs/hyprland/.config/hypr/theme.conf";

  palette =
    theme: qml: wallpaper:
    pkgs.runCommand "laptop-theme-${theme}" { } ''
      mkdir "$out"
      ln -s ${hypr}/${theme}.conf "$out/theme.conf"
      ln -s ${quickshell}/${qml}.qml "$out/Theme.qml"
      ln -s ${foot}/${theme}.ini "$out/foot.ini"
      substitute ${hypr}/${theme}_hyprpaper.conf "$out/hyprpaper.conf" \
        --replace-fail "/home/gws/dotfiles/wallpapers/${baseNameOf wallpaper}" "${wallpaper}"
    '';
in
{
  imports = [ ./foot.nix ];

  xdg.configFile = {
    hypr.source = pkgs.runCommand "laptop-hyprland-config" { } ''
      mkdir "$out"
      cp -R --no-preserve=mode ${hypr}/. "$out"
      rm "$out/theme.conf" "$out/hyprpaper.conf"
      ln -s ${lib.escapeShellArg "${current}/theme.conf"} "$out/theme.conf"
      ln -s ${lib.escapeShellArg "${current}/hyprpaper.conf"} "$out/hyprpaper.conf"
    '';
    quickshell.source = pkgs.runCommand "laptop-quickshell-config" { } ''
      mkdir "$out"
      cp -R --no-preserve=mode ${quickshell}/. "$out"
      rm "$out/Theme.qml" "$out/EnergyMeter.qml" "$out/ScreenTime.qml"
      ln -s ${lib.escapeShellArg "${current}/Theme.qml"} "$out/Theme.qml"
      substituteInPlace "$out/AppLauncher.qml" \
        --replace-fail 'readonly property string editableConfigRoot: ""' \
          ${lib.escapeShellArg "readonly property string editableConfigRoot: ${builtins.toJSON editableConfigRoot}"}
      # The checkout's relative links reach outside the Quickshell directory.
      cp ${../../../packages/energy-meter/qml/EnergyMeter.qml} "$out/EnergyMeter.qml"
      substitute ${screenTime}/qml/ScreenTime.qml "$out/ScreenTime.qml" \
        --replace-fail '(Quickshell.env("HOME") || "") + "/dotfiles/packages/screen-time/screen-time.py"' \
          '"${screenTime}/screen-time.py"' \
        --replace-fail '"python3", script' '"${pkgs.python314}/bin/python3", script'
    '';
  };

  xdg.stateFile = {
    "dotfiles-theme/mocha".source =
      palette "mocha" "Mocha"
        ../../../wallpapers/flatppuccin_4k_macchiato.png;
    "dotfiles-theme/latte".source = palette "latte" "Latte" ../../../wallpapers/magenta.png;
  };
  dotfiles.foot.themePath = "${current}/foot.ini";

  home.activation.checkQuickshellOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-quickshell-target.sh} \
      ${lib.escapeShellArg "${config.xdg.configHome}/quickshell"} \
      ${lib.escapeShellArg "${config.xdg.configFile.quickshell.source}"}
  '';
  home.activation.checkLaptopTheme = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
    theme_state=${lib.escapeShellArg state}
    if [[ -L $theme_state || ( -e $theme_state && ! -d $theme_state ) ]]; then
      echo "Desktop theme: preserve $theme_state before activation" >&2
      exit 1
    fi
    if [[ -e $theme_state/current || -L $theme_state/current ]]; then
      case "$(readlink -- "$theme_state/current" || true)" in
        mocha|latte) ;;
        *) echo "Desktop theme: preserve $theme_state/current before activation" >&2; exit 1 ;;
      esac
    fi
  '';
  home.activation.initLaptopTheme =
    lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ]
      ''
        if [[ ! -e ${lib.escapeShellArg current} && ! -L ${lib.escapeShellArg current} ]]; then
          theme=mocha
          case "$(readlink ${lib.escapeShellArg legacyTheme} || true)" in
            */latte.conf|latte.conf) theme=latte ;;
          esac
          run mkdir -p -- ${lib.escapeShellArg state}
          run ln -sT -- "$theme" ${lib.escapeShellArg current}
        fi
      '';
}
