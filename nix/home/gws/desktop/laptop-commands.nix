{
  config,
  lib,
  pkgs,
  ...
}:
let
  lock = pkgs.writeShellApplication {
    name = "lock";
    runtimeInputs = with pkgs; [
      procps
      swaylock
      util-linux
    ];
    text = ''
      export DOTFILES_THEME_STATE=${lib.escapeShellArg "${config.xdg.stateHome}/dotfiles-theme"}
      exec ${pkgs.bash}/bin/bash ${../../../../bins/lock}
    '';
  };
  # slurp 1.5 treats the hovered output (-o) as a drag from (0,0)
  # when Shift from Super+Shift+S is released before the first click.
  screenSlurp = pkgs.slurp.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace main.c --replace-fail \
        'if (current->has_selection) {' \
        'if (current->has_selection && (current == &seat->touch_selection || seat->button_state == WL_POINTER_BUTTON_STATE_PRESSED)) {'
      substituteInPlace render.c --replace-fail \
        'if (!current_selection->has_selection) {' \
        'if (!current_selection->has_selection || (current_selection == &seat->pointer_selection && seat->button_state == WL_POINTER_BUTTON_STATE_RELEASED)) {'
    '';
  });
  screen = pkgs.writeShellApplication {
    name = "screen";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      grim
      screenSlurp
      still
      wl-clipboard
    ];
    text = ''
      if [[ ''${1:-} == area ]]; then
        export SCREEN_FROZEN=1
        exec still -c 'exec ${pkgs.bash}/bin/bash ${../../../../bins/screen} area'
      fi
      exec ${pkgs.bash}/bin/bash ${../../../../bins/screen} "$@"
    '';
  };
  syncOkularTheme = pkgs.writeShellApplication {
    name = "sync_okular_theme";
    runtimeInputs = [ pkgs.kdePackages.kconfig ];
    text = ''
      exec ${pkgs.bash}/bin/bash ${../../../../scripts/sync_okular_theme.sh} "$@"
    '';
  };
  toggleTheme = pkgs.writeShellApplication {
    name = "toggle_theme";
    runtimeInputs = with pkgs; [
      coreutils
      glib
      jq
      kdePackages.kconfig
      procps
      syncOkularTheme
      util-linux
    ];
    text = ''
      export DOTFILES_THEME_STATE=${lib.escapeShellArg "${config.xdg.stateHome}/dotfiles-theme"}
      exec ${pkgs.bash}/bin/bash ${../../../../bins/toggle_theme} "$@"
    '';
  };
in
{
  home.packages = [
    lock
    screen
    toggleTheme
  ];
}
