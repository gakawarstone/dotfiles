{
  config,
  lib,
  pkgs,
  ...
}:

let
  termFileChooser = pkgs.xdg-desktop-portal-termfilechooser.overrideAttrs (
    old:
    # 1.5.0 passes paths as arguments instead of interpolating them into shell commands.
    lib.optionalAttrs (lib.versionOlder old.version "1.5.1") {
      version = "1.5.0";
      src = pkgs.fetchFromGitHub {
        owner = "hunkyburrito";
        repo = "xdg-desktop-portal-termfilechooser";
        tag = "v1.5.0";
        hash = "sha256-U3Fv6Q8HYQEi8rZfGUJCEMVxZwxtpQNIAwctKWDyjZw=";
      };
      # The release still escapes apostrophes in paths before passing them to execvp.
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/filechooser/filechooser.c \
          --replace-fail 'directory, escaped_path,' 'directory, current_folder,' \
          --replace-fail 'false, false, escaped_path,' 'false, false, path,'
        sed -i \
          -e '/^static char \*escape_path(/,/^}/d' \
          -e '/char \*escaped_path = escape_path(/d' \
          -e '/free(escaped_path);/d' \
          src/filechooser/filechooser.c
      '';
    }
  );
  # Quickshell's VPN and PS5 helpers use these commands.
  quickshellPath = lib.makeBinPath [
    pkgs.networkmanager
    pkgs.openconnect
    pkgs.python3
    pkgs.foot
    pkgs.glib
  ];
  quickshellWithEffects = pkgs.symlinkJoin {
    name = "quickshell-with-effects";
    paths = [ pkgs.quickshell ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/quickshell" \
        --prefix PATH : "${quickshellPath}" \
        --prefix QML_IMPORT_PATH : "${pkgs.qt6.qt5compat}/lib/qt-6/qml"
      wrapProgram "$out/bin/qs" \
        --prefix PATH : "${quickshellPath}" \
        --prefix QML_IMPORT_PATH : "${pkgs.qt6.qt5compat}/lib/qt-6/qml"
    '';
  };
in
{
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  services = {
    greetd = {
      enable = true;
      settings.default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session --sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions";
        user = "greeter";
      };
    };

    gnome.gnome-keyring.enable = true;
  };

  security.polkit.enable = true;

  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      termFileChooser
    ];
  };

  environment = {
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      XDG_CURRENT_DESKTOP = "Hyprland";
      XDG_SESSION_DESKTOP = "Hyprland";
    };

    systemPackages = with pkgs; [
      brightnessctl
      kdePackages.dolphin
      dunst
      foot
      grim
      hyprpaper
      libnotify
      networkmanagerapplet
      playerctl
      quickshellWithEffects
      slurp
      swaylock
      wl-clipboard
      wofi
    ];
  };
}
