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
  # Keep the repository layout used by the tests, but let Nix reuse each
  # result when an unrelated file in the flake changes.
  sourceFor =
    paths:
    pkgs.lib.fileset.toSource {
      root = ../..;
      fileset = pkgs.lib.fileset.unions paths;
    };
  tests = {
    desktop-config = import ./desktop-config.nix { inherit pkgs hosts homes; };

    problem-notification = import ./problem-notification.nix { inherit pkgs hosts homes; };

    git-config = import ./git-config.nix { inherit pkgs hosts homes; };

    agent-settings = import ./agent-settings.nix {
      inherit pkgs hosts homes;
      source = sourceFor [
        ../../tests/test_merge_settings.py
        ../home/gws/lib/merge-settings.py
        ../../configs/agents/AGENTS.md
        ../../configs/codex/shared-config.toml
        ../../configs/claude/shared-settings.json
      ];
    };

    shared-skill-targets =
      pkgs.runCommand "shared-skill-targets"
        {
          src = sourceFor [
            ../../tests/shared-skill-targets.sh
            ../home/gws/check-shared-skill-targets.sh
          ];
        }
        ''
          bash "$src"/tests/shared-skill-targets.sh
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
          python3 -B ${../../tests/check_fish.py} ${../../configs/fish/.config/fish} ${pkgs.fish}/bin/fish
          touch "$out"
        '';

    mutable-config-targets =
      pkgs.runCommand "mutable-config-targets"
        {
          src = sourceFor [
            ../../tests
            ../home/gws
            ../../configs/zen
            ../../scripts/install_zen_policy.sh
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.gawk
            pkgs.python3
          ];
        }
        ''
          python3 -B -m unittest discover -s "$src"/tests -p 'test_*_ownership.py'
          touch "$out"
        '';

    thunderbird-policy =
      pkgs.runCommand "thunderbird-policy"
        {
          src = sourceFor [
            ../../tests/test_thunderbird_policy.py
            ../../scripts/install_thunderbird_policy.sh
            ../home/gws/lib/check-files.sh
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.python3
          ];
        }
        ''
          python3 -B "$src"/tests/test_thunderbird_policy.py
          touch "$out"
        '';

    machine-commands =
      pkgs.runCommand "machine-commands"
        {
          src = sourceFor [
            ../../tests/test_arch_packages.py
            ../../tests/test_check_overrides.py
            ../../tests/test_laptop_builds.py
            ../../tests/test_machine_commands.py
            ../../tests/test_upgrade.py
            ../../Makefile
            ../Makefile
            ../hosts
            ../scripts/cached-packages.json
            ../scripts/laptop-builds.py
            ../scripts/local-builds.json
            ../modules/system/base.nix
            ../../scripts/clean-user-caches.sh
            ../../scripts/arch-packages.sh
            ../../scripts/arch-packages.txt
            ../../scripts/check-overrides.sh
            ../../scripts/check-telegram.py
            ../../scripts/detect-configuration.sh
            ../../scripts/generation.sh
            ../../scripts/upgrade.sh
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.findutils
            pkgs.git
            pkgs.gnumake
            pkgs.python3
            pkgs.ripgrep
          ];
        }
        ''
          python3 -B "$src"/tests/test_machine_commands.py
          python3 -B "$src"/tests/test_arch_packages.py
          python3 -B "$src"/tests/test_check_overrides.py
          python3 -B "$src"/tests/test_laptop_builds.py
          python3 -B "$src"/tests/test_upgrade.py
          touch "$out"
        '';

    dictate =
      let
        voices = "https://huggingface.co/rhasspy/piper-voices/resolve/6992629d6fdfcf57cbf19cae34e747a532a390f6";
        # The voices read the start of the Wikipedia article about rainbows.
        russian = pkgs.fetchurl {
          url = "${voices}/ru/ru_RU/irina/medium/samples/speaker_0.mp3";
          hash = "sha256-SWwbKNVciW28XVpFm/Uf7DbgHy5fNrD0FCvcSMX5daE=";
        };
        english = pkgs.fetchurl {
          url = "${voices}/en/en_US/lessac/medium/samples/speaker_0.mp3";
          hash = "sha256-UJUiSSU+ZvjUSKzmqLHKMu7hIJqkGoGJjYPnGXnIbFI=";
        };
        german = pkgs.fetchurl {
          url = "${voices}/de/de_DE/thorsten/medium/samples/speaker_0.mp3";
          hash = "sha256-IQyFGeNGqh7rta8sfR5Us2kaA4eEnFjPDCL1REb6D8M=";
        };
      in
      pkgs.runCommand "dictate-test"
        {
          nativeBuildInputs = [
            pkgs.dictate
            pkgs.ffmpeg-headless
            pkgs.python3
          ];
        }
        ''
          ffmpeg -v error -i ${russian} -ar 16000 -ac 1 -f s16le ru.raw
          ffmpeg -v error -i ${english} -ar 16000 -ac 1 -f s16le en.raw
          ffmpeg -v error -i ${german} -ar 16000 -ac 1 -f s16le de.raw
          DICTATE_SPEECH=$PWD python3 -B ${../../tests/test_dictate.py}
          touch "$out"
        '';

    desktop-scripts =
      pkgs.runCommand "desktop-scripts"
        {
          src = sourceFor [
            ../../tests
            ../../bins
            ../../scripts/sync_okular_theme.sh
            ../../configs/hyprland
            ../../configs/ps5-pro/.local/share/gta-vi-ps5
            ../../configs/quickshell/.config/quickshell/scripts
            ../home/gws/services/codex-window.py
            ../home/gws/services/ipad-touch.py
            ../home/gws/services/outdated-notification.py
            ../home/gws/services/problem-notification.py
            ../home/gws/services/worktree-cleanup.py
            ../../packages/screen-time/screen-time.py
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.findutils
            pkgs.gawk
            pkgs.git
            pkgs.jq
            pkgs.lua
            pkgs.media-spectrum
            pkgs.procps
            pkgs.screen-time
            quickshell.python
            pkgs.util-linux
          ];
        }
        ''
          cd "$src"
          python3 -B -c 'from PIL import Image, ImageChops, ImageOps'
          lua tests/test_hyprland_profiles.lua ${archConfig."dotfiles/game-rules.lua".source}
          lua tests/test_ipad_idle.lua
          python3 -B tests/test_ipad_touch.py
          python3 -B tests/test_game_library.py ${archConfig."dotfiles/games.json".source}
          python3 -B configs/quickshell/.config/quickshell/scripts/test_hsfl_vpn.py
          python3 -B configs/quickshell/.config/quickshell/scripts/test_claude_usage.py
          python3 -B tests/test_codex_usage.py
          python3 -B tests/test_hyprland_autostart.py
          python3 -B tests/test_codex_window.py
          HYPRIDLE_CONF=${hosts.gklaptop.config.home-manager.users.gws.dotfiles.idle.configFile} python3 -B tests/test_lock.py
          python3 -B tests/test_media_spectrum.py
          python3 -B tests/test_outdated_notification.py
          python3 -B tests/test_problem_notification.py
          python3 -B tests/test_ps5_pro.py
          python3 -B tests/test_screen.py
          python3 -B tests/test_screen_time.py
          python3 -B tests/test_toggle_theme.py
          python3 -B tests/test_worktree_cleanup.py
          touch "$out"
        '';

    auto-update =
      pkgs.runCommand "auto-update"
        {
          src = sourceFor [
            ../../tests/test_auto_update.py
            ../packages/auto-update/launch.sh
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.findutils
            pkgs.python3
            pkgs.util-linux
          ];
        }
        ''
          python3 -B "$src"/tests/test_auto_update.py
          touch "$out"
        '';

    # Only here: outside the sandbox the test keys would reach the real GPG agent.
    key-backup =
      pkgs.runCommand "key-backup-test"
        {
          src = sourceFor [
            ../../tests/test_key_backup.py
            ../../packages/key-backup
            ../../docs/key-recovery.md
          ];

          nativeBuildInputs = [
            pkgs.age
            pkgs.git
            pkgs.gnupg
            pkgs.openssh
            pkgs.pass
            pkgs.pinentry-tty
            pkgs.python3
            pkgs.sops
          ];
        }
        ''
          python3 -B "$src"/tests/test_key_backup.py
          ${pkgs.lib.getExe pkgs.key-backup} --help > /dev/null
          touch "$out"
        '';

    local-models =
      pkgs.runCommand "local-models"
        {
          src = sourceFor [
            ../../tests/test_download_models.py
            ../../tests/test_local_qwen_server.py
            ../../bins/local-qwen-server
            ../../bins/local-qwen-server-remote
            ../../scripts/download-models.sh
          ];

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
          python3 -B "$src"/tests/test_download_models.py
          python3 -B "$src"/tests/test_local_qwen_server.py
          touch "$out"
        '';

    sunshine-config-sync =
      pkgs.runCommand "sunshine-config-sync"
        {
          src = sourceFor [
            ../../tests/test_sunshine_config_sync.py
            ../home/gws/sync-sunshine-config.sh
            ../home/gws/check-sunshine-templates.sh
            ../../scripts/install_ipad_screen.sh
            ../../bins/ipad-screen
            ../../configs/sunshine-ipad
          ];

          nativeBuildInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.diffutils
            pkgs.python3
            pkgs.util-linux
          ];
        }
        ''
          python3 -B "$src"/tests/test_sunshine_config_sync.py
          touch "$out"
        '';
  };
in
packages
// tests
// {
  test-suite = pkgs.linkFarm "dotfiles-tests" tests;

  # Not in the test suite: it downloads the kernel and compiles its modules.
  gkpc-system = import ./gkpc-system.nix { inherit pkgs hosts; };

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
