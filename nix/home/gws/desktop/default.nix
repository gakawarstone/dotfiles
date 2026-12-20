{
  config,
  lib,
  pkgs,
  ...
}:
let
  sources = ../../../../configs;
  checkout = "${config.home.homeDirectory}/dotfiles/configs";
  current = "${config.xdg.stateHome}/dotfiles-theme/current";
  hypr = "hyprland/.config/hypr";
  shell = "quickshell/.config/quickshell";

  # Keep the existing directory-level HM links. On Arch, edits to files and
  # subdirectories are live, while the theme links belong to the generation.
  editable =
    path: overrides:
    pkgs.linkFarm (baseNameOf path + "-editable") (
      lib.mapAttrs (name: _: "${checkout}/${path}/${name}") (builtins.readDir (sources + "/${path}"))
      // overrides
    );
  subApp = name: editable "${shell}/${name}" { "Theme.qml" = "${current}/Theme.qml"; };
  mail = sources + "/${shell}/gkmail";
  isEditable = config.dotfiles.editableDesktop;
in
{
  imports = [
    ./theme.nix
    ./foot.nix
    ./games.nix
  ];
  options.dotfiles.editableDesktop = lib.mkEnableOption "desktop files from the editable checkout";

  config = {
    home.packages = [
      (pkgs.runCommand "gkmail" { } ''
        install -Dm755 ${mail}/gkmail "$out/bin/gkmail"
        patchShebangs "$out/bin"
        install -Dm644 ${mail}/gkmail.desktop "$out/share/applications/gkmail.desktop"
        install -Dm644 ${mail}/gkmail.svg "$out/share/icons/hicolor/scalable/apps/gkmail.svg"
      '')
    ];

    xdg.configFile.hypr.source =
      if isEditable then
        editable hypr {
          "theme.conf" = "${current}/theme.conf";
          "hyprpaper.conf" = "${current}/hyprpaper.conf";
        }
      else
        pkgs.runCommand "laptop-hyprland-config" { } ''
          mkdir "$out"
          cp -R --no-preserve=mode ${sources + "/${hypr}"}/. "$out"
          ln -sfnT ${lib.escapeShellArg "${current}/theme.conf"} "$out/theme.conf"
          ln -sfnT ${lib.escapeShellArg "${current}/hyprpaper.conf"} "$out/hyprpaper.conf"
        '';

    xdg.configFile.quickshell.source =
      if isEditable then
        editable shell {
          "Theme.qml" = "${current}/Theme.qml";
          kaufland = subApp "kaufland";
          parcels = subApp "parcels";
        }
      else
        pkgs.runCommand "laptop-quickshell-config" { } ''
          mkdir "$out"
          cp -R --no-preserve=mode ${sources + "/${shell}"}/. "$out"
          ln -sfnT ${lib.escapeShellArg "${current}/Theme.qml"} "$out/Theme.qml"
          # These checkout links reach outside the Quickshell directory.
          cp --remove-destination ${../../../../packages/energy-meter/qml/EnergyMeter.qml} "$out/EnergyMeter.qml"
          cp --remove-destination ${../../../../packages/screen-time/qml/ScreenTime.qml} "$out/ScreenTime.qml"
          cp --remove-destination ${../../../../packages/screen-time/screen-time.py} "$out/scripts/screen-time.py"
        '';

    home.activation.checkQuickshellOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      ${pkgs.bash}/bin/bash ${../check-quickshell-target.sh} \
        ${lib.escapeShellArg "${config.xdg.configHome}/quickshell"} \
        ${lib.escapeShellArg "${config.xdg.configFile.quickshell.source}"}
    '';
    home.activation.checkHyprlandOwnership = lib.mkIf isEditable (
      lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        ${pkgs.bash}/bin/bash ${../check-hyprland-target.sh} \
          ${lib.escapeShellArg "${config.xdg.configHome}/hypr"} \
          ${lib.escapeShellArg "${checkout}/${hypr}"}
      ''
    );
  };
}
