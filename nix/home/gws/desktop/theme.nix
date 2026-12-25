{
  config,
  lib,
  pkgs,
  ...
}:
let
  sources = ../../../../configs;
  state = "${config.xdg.stateHome}/dotfiles-theme";
  checkout = "${config.home.homeDirectory}/dotfiles/configs";
  legacyTheme = "${checkout}/hyprland/.config/hypr/theme.conf";
  source =
    path:
    if config.dotfiles.editableDesktop then
      "${checkout}/${path}"
    else
      "${sources + "/${dirOf path}"}/${baseNameOf path}";
  palette =
    theme: qml: css: wallpaper:
    pkgs.linkFarm "desktop-theme-${theme}" {
      "theme.conf" = source "hyprland/.config/hypr/${theme}.conf";
      "Theme.qml" = source "quickshell/.config/quickshell/${qml}.qml";
      "foot.ini" = source "foot/.config/foot/${theme}.ini";
      "swaylock.conf" =
        if config.dotfiles.editableDesktop then
          source "swaylock/${theme}.conf"
        else
          pkgs.writeText "swaylock.conf" (
            builtins.replaceStrings
              [ "/home/gws/dotfiles/wallpapers/generated/lock-${theme}.png" ]
              [ "${../../../../wallpapers/generated + "/lock-${theme}.png"}" ]
              (builtins.readFile (../../../../configs/swaylock + "/${theme}.conf"))
          );
      "gtk.css" = source "gtk3/.config/gtk-3.0/${css}";
      "hyprpaper.conf" =
        if config.dotfiles.editableDesktop then
          source "hyprland/.config/hypr/${theme}_hyprpaper.conf"
        else
          pkgs.writeText "hyprpaper.conf" ''
            wallpaper {
                monitor =
                path = ${wallpaper}
                fit_mode = cover
            }
          '';
    };
in
{
  xdg.stateFile = {
    "dotfiles-theme/mocha".source =
      palette "mocha" "Mocha" "gtk.css"
        ../../../../wallpapers/generated/lake-cabin.png;
    "dotfiles-theme/latte".source =
      palette "latte" "Latte" "latte.css"
        ../../../../wallpapers/generated/latte-dunes.png;
  };

  home.activation.checkDesktopTheme = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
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
  home.activation.initDesktopTheme =
    lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ]
      ''
        theme_state=${lib.escapeShellArg state}
        if [[ ! -e $theme_state/current && ! -L $theme_state/current ]]; then
          theme=mocha
          case "$(readlink ${lib.escapeShellArg legacyTheme} || true)" in
            */latte.conf|latte.conf) theme=latte ;;
          esac
          run mkdir -p -- "$theme_state"
          run ln -sT -- "$theme" "$theme_state/current"
        fi
      '';
}
