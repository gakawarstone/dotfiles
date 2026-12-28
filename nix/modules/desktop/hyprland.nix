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
  quickshellWithEffects = import ./quickshell.nix { inherit pkgs; };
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

  # Trash, network folders and phones in Nautilus.
  services.gvfs.enable = true;

  environment = {
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      XDG_CURRENT_DESKTOP = "Hyprland";
      XDG_SESSION_DESKTOP = "Hyprland";
    };

    systemPackages = with pkgs; [
      brightnessctl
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
