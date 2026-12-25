{
  pkgs,
  source,
  packages,
  hosts,
  homes,
}:
let
  quickshell = import ../modules/desktop/quickshell.nix { inherit pkgs; };
  archConfig = homes."gws@arch".config.xdg.configFile;
  tests = {
    desktop-config = import ./desktop-config.nix { inherit pkgs hosts homes; };

    git-config = import ./git-config.nix { inherit pkgs hosts homes; };

    agent-settings = import ./agent-settings.nix {
      inherit
        pkgs
        source
        hosts
        homes
        ;
    };

    shared-skill-targets = pkgs.runCommand "shared-skill-targets" { } ''
      bash ${source}/tests/shared-skill-targets.sh
      touch "$out"
    '';

    fish-config =
      pkgs.runCommand "fish-config"
        {
          nativeBuildInputs = [
            pkgs.fish
            pkgs.python3
          ];
        }
        ''
          python3 -B ${source}/tests/check_fish.py ${source}/configs/fish/.config/fish ${pkgs.fish}/bin/fish
          touch "$out"
        '';

    mutable-config-targets =
      pkgs.runCommand "mutable-config-targets"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.gawk
            pkgs.python3
          ];
        }
        ''
          python3 -B -m unittest discover -s ${source}/tests -p 'test_*_ownership.py'
          touch "$out"
        '';

    thunderbird-policy =
      pkgs.runCommand "thunderbird-policy"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.python3
          ];
        }
        ''
          python3 -B ${source}/tests/test_thunderbird_policy.py
          touch "$out"
        '';

    machine-commands =
      pkgs.runCommand "machine-commands"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.gnumake
            pkgs.python3
            pkgs.ripgrep
          ];
        }
        ''
          python3 -B ${source}/tests/test_machine_commands.py
          touch "$out"
        '';

    desktop-scripts =
      pkgs.runCommand "desktop-scripts"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.gawk
            pkgs.jq
            pkgs.lua
            pkgs.media-spectrum
            pkgs.screen-time
            quickshell.python
            pkgs.util-linux
          ];
        }
        ''
          cd ${source}
          python3 -B -c 'from PIL import Image, ImageChops, ImageOps'
          lua tests/test_hyprland_profiles.lua ${archConfig."dotfiles/game-rules.lua".source}
          python3 -B tests/test_game_library.py ${archConfig."dotfiles/games.json".source}
          python3 -B configs/quickshell/.config/quickshell/scripts/test_hsfl_vpn.py
          python3 -B configs/quickshell/.config/quickshell/scripts/test_claude_usage.py
          python3 -B tests/test_hyprland_autostart.py
          python3 -B tests/test_dictation_engine.py
          python3 -B tests/test_docker_image_cleanup.py
          python3 -B tests/test_lock.py
          python3 -B tests/test_media_spectrum.py
          python3 -B tests/test_screen.py
          python3 -B tests/test_screen_time.py
          python3 -B tests/test_toggle_theme.py
          touch "$out"
        '';

    auto-update =
      pkgs.runCommand "auto-update"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.findutils
            pkgs.python3
            pkgs.util-linux
          ];
        }
        ''
          python3 -B ${source}/tests/test_auto_update.py
          touch "$out"
        '';

    local-models =
      pkgs.runCommand "local-models"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.curl
            pkgs.jq
            pkgs.python3
            pkgs.util-linux
          ];
        }
        ''
          python3 -B ${source}/tests/test_download_models.py
          touch "$out"
        '';

    sunshine-config-sync =
      pkgs.runCommand "sunshine-config-sync"
        {
          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.diffutils
            pkgs.python3
            pkgs.util-linux
          ];
        }
        ''
          python3 -B ${source}/tests/test_sunshine_config_sync.py
          touch "$out"
        '';
  };
in
packages
// tests
// {
  test-suite = pkgs.linkFarm "dotfiles-tests" tests;

  # Force the complete derivations: checking their type alone can miss lazy
  # option conflicts in generated configuration files.
  host-evaluation = builtins.deepSeq (builtins.mapAttrs (
    _: host: host.config.system.build.toplevel.drvPath
  ) hosts) (pkgs.runCommand "host-evaluation" { } ''touch "$out"'');

  home-evaluation = builtins.deepSeq (builtins.mapAttrs (
    _: home: home.activationPackage.drvPath
  ) homes) (pkgs.runCommand "home-evaluation" { } ''touch "$out"'');

  formatting =
    pkgs.runCommand "nix-formatting"
      {
        nativeBuildInputs = [
          pkgs.nixfmt
          pkgs.ripgrep
          pkgs.findutils
        ];
      }
      ''
        cd ${source}
        rg --files --hidden -g '*.nix' -g '!.git/**' -0 | xargs -0 -r nixfmt --check
        touch "$out"
      '';
}
