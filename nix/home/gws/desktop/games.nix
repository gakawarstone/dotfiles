{
  config,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  proton = "${home}/PortProton/data";
  steam = id: name: steamAppId: {
    inherit id name steamAppId;
    icon = "steam_icon_${steamAppId}";
  };

  # Waydroid never draws this game in a window of its own, so show the full UI.
  # Closing the window leaves the game and its music running, so stop Android.
  clashRoyale = pkgs.writeShellScript "clash-royale" ''
    pkg=com.supercell.clashroyale

    # A second click only brings back the full UI.
    exec 9> "''${XDG_RUNTIME_DIR:-/tmp}/clash-royale.lock"
    flock -n 9 || exec waydroid show-full-ui

    # Without a running session this command starts one and stays in the foreground.
    waydroid app launch "$pkg" 9>&- &
    for _ in {1..90}; do
      if [ "$(waydroid prop get waydroid.active_apps 2>/dev/null)" = "$pkg" ]; then
        waydroid show-full-ui
        break
      fi
      sleep 1
    done

    # Waydroid sometimes opens a new window right after a close, and Hyprland can
    # give it the old address. The stable ID still tells them apart.
    window_id() { hyprctl clients | awk '/^\tclass: / { own = $2 == "Waydroid" } own && /^\tstableID: / { print $2; exit }'; }
    window=
    for _ in {1..10}; do
      sleep 1
      window=$(window_id)
      [ -z "$window" ] || break
    done
    while [ -n "$window" ] && [ "$(window_id)" = "$window" ]; do sleep 1; done

    # Keep the session if another Android app was opened meanwhile.
    case $(waydroid prop get waydroid.active_apps 2>/dev/null) in
      "" | none | Waydroid | "$pkg") waydroid session stop ;;
    esac
    wait
  '';

  # IDs match existing desktop filenames (without .desktop) and local history.
  games = [
    {
      id = "GTA3";
      name = "GTA III – The Definitive Edition";
      portProton = "${home}/Games/GTA III DE/PlayGTA3.exe";
      icon = "${proton}/img/GSE.png";
      artwork = "${config.xdg.configHome}/quickshell/artwork/gta3.jpg";
    }
    {
      id = "ACBlack Flag";
      name = "Assassin’s Creed IV Black Flag";
      portProton = "${home}/Games/AC4_Black_Flag/ACBlackFlag.exe";
      icon = "${proton}/img/ACBlackFlag.png";
    }
    {
      id = "Red Dead Redemption";
      name = "Red Dead Redemption";
      portProton = "${proton}/prefixes/DEFAULT/drive_c/Program Files (x86)/by Decepticon/Red Dead Redemption/RDR.exe";
      icon = "${proton}/img/Red_Dead_Redemption.png";
    }
    {
      id = "clash-royale";
      name = "Clash Royale";
      icon = "${config.xdg.dataHome}/waydroid/data/icons/com.supercell.clashroyale.png";
      command = [ "${clashRoyale}" ];
      tryExec = "waydroid";
    }
    (steam "Counter-Strike 2" "Counter-Strike 2" "730")
    (steam "Cyberpunk 2077" "Cyberpunk 2077" "1091500")
    (steam "EA SPORTS FIFA 21" "EA SPORTS™ FIFA 21" "1313860")
    (steam "Euro Truck Simulator 2" "Euro Truck Simulator 2" "227300")
    (steam "Game Dev Tycoon" "Game Dev Tycoon" "239820")
    (steam "Hitman 2 Silent Assassin" "Hitman 2: Silent Assassin" "6850")
    (steam "SnowRunner" "SnowRunner" "1465360")
    (
      (steam "Red Dead Redemption 2" "Red Dead Redemption 2" "1174180")
      // {
        rules = ''
          hl.window_rule({
              name = "rdr2-fullscreen",
              match = {
                  class = "^(steam_app_1174180|RDR2\\.exe)$",
                  title = "^Red Dead Redemption 2$",
              },
              fullscreen = true,
          })
        '';
      }
    )
  ];

  render =
    game:
    let
      isSteam = game ? steamAppId;
      isProton = game ? portProton;
      start = "${proton}/scripts/start.sh";
      cwd = game.cwd or (if isProton then dirOf start else null);
      args =
        if isSteam then
          [
            "steam"
            "-silent"
            "steam://rungameid/${game.steamAppId}"
          ]
        else if isProton then
          config.dotfiles.portProton.runner
          ++ [
            start
            game.portProton
          ]
        else
          game.command;
      prefix = lib.optionals (game ? gamescope) ([ "gamescope" ] ++ game.gamescope ++ [ "--" ]);
      launcher = pkgs.writeShellScript "launch-game" ''
        set -eu
        ${lib.optionalString (cwd != null) "cd -- ${lib.escapeShellArg cwd}"}
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            key: value:
            assert builtins.match "[A-Za-z_][A-Za-z0-9_]*" key != null;
            "export ${key}=${lib.escapeShellArg value}"
          ) (game.env or { })
        )}
        ${lib.optionalString isSteam ''
          # Quickshell supplies the client discovered with this manifest.
          if (( $# )); then exec ${lib.escapeShellArgs prefix} "$@"; fi
        ''}
        exec ${lib.escapeShellArgs (prefix ++ args)}
      '';
    in
    assert
      lib.count (key: builtins.hasAttr key game) [
        "steamAppId"
        "portProton"
        "command"
      ] == 1;
    {
      desktop = {
        name = "share/applications/${game.id}.desktop";
        path = pkgs.writeText "game.desktop" ''
          [Desktop Entry]
          Type=Application
          Name=${game.name}
          Icon=${game.icon}
          Exec=${launcher}
          TryExec=${game.tryExec or (builtins.head args)}
          Categories=Game;
          StartupNotify=true
        '';
      };
      entry = {
        inherit (game) name icon;
        desktopId = game.id;
        id = if isSteam then "steam:${game.steamAppId}" else game.id;
        source =
          if isSteam then
            "Steam"
          else if isProton then
            "PortProton"
          else
            "";
        command = [ "${launcher}" ];
      }
      // builtins.intersectAttrs {
        steamAppId = null;
        portProton = null;
        artwork = null;
        cover = null;
      } game;
    };
  rendered = map render games;
in
{
  options.dotfiles.portProton.runner = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Command that starts PortProton's scripts. NixOS needs an FHS environment.";
  };

  config.home.packages = [ (pkgs.linkFarm "game-shortcuts" (map (g: g.desktop) rendered)) ];
  config.xdg.configFile."dotfiles/games.json".text = builtins.toJSON (map (g: g.entry) rendered);
  config.xdg.configFile."dotfiles/game-rules.lua".text = lib.concatMapStringsSep "\n" (
    g: g.rules or ""
  ) games;
}
