# Run from the repository root with nix build --no-link --impure --file tests/gklaptop-trial-rollback.nix.
let
  inherit ((builtins.getFlake (toString ../.)).inputs) nixpkgs home-manager;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
in
pkgs.testers.runNixOSTest {
  name = "gklaptop-trial-rollback";

  nodes.machine = { lib, pkgs, ... }: {
    imports = [ home-manager.nixosModules.home-manager ];
    virtualisation.useBootLoader = true;
    boot.loader.grub.enable = true;

    users.users.gws.isNormalUser = true;
    home-manager.useUserPackages = true;
    home-manager.users.gws.home.stateVersion = "26.05";

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "trial-home-paths" (builtins.readFile ../scripts/trial-home-paths.sh))
      (pkgs.writeShellScriptBin "toggle_theme" (builtins.readFile ../bins/toggle_theme))
    ];

    specialisation.older.configuration = {
      environment.etc."rollback-generation".text = "older\n";
      home-manager.users.gws = {
        imports = [ ../nix/home/gws/desktop ];
        xdg.configFile.hypr.source = lib.mkForce (pkgs.writeTextDir "hyprland.lua" "older config\n");
        xdg.configFile.quickshell.source = lib.mkForce (pkgs.writeTextDir "shell.qml" "older panel\n");
      };
    };

    specialisation.trial.configuration = {
      environment.etc."rollback-generation".text = "trial\n";
      home-manager.users.gws = {
        imports = [ ../nix/home/gws/desktop ];
        xdg.configFile."fish/config.fish".text = "trial fish\n";
      };
    };
  };

  testScript = ''
    import shlex

    home = "/home/gws"
    theme_state = f"{home}/.local/state/dotfiles-theme"

    def as_user(command):
        return machine.succeed("runuser -u gws -- bash -c " + shlex.quote(command))

    def paths(action, suffix):
        return as_user(f"trial-home-paths {action} {suffix} .config/hypr .config/fish/config.fish")

    def activate_trial(suffix):
        paths("save", suffix)
        machine.succeed("/run/booted-system/specialisation/trial/bin/switch-to-configuration test")
        machine.wait_for_unit("home-manager-gws.service")
        machine.succeed(
            "grep -qx trial /etc/rollback-generation",
            f"readlink -f {home}/.config/hypr/hyprland.lua | grep -q '^/nix/store/'",
            f"readlink -f {home}/.config/quickshell/shell.qml | grep -q '^/nix/store/'",
            f"grep -qx 'trial fish' {home}/.config/fish/config.fish",
        )

    machine.start()
    machine.wait_for_unit("home-manager-gws.service")
    as_user(
        'mkdir -p "$HOME/.config/hypr" "$HOME/.config/fish"; '
        'echo original > "$HOME/.config/hypr/hyprland.lua"; '
        'echo local-fish > "$HOME/fish-source"; '
        'ln -s ../../fish-source "$HOME/.config/fish/config.fish"'
    )
    as_user(
        'legacy="$HOME/dotfiles/configs/hyprland/.config/hypr"; '
        'mkdir -p "$legacy" "$HOME/bin"; '
        'ln -s latte.conf "$legacy/theme.conf"; '
        'printf "#!/bin/sh\nexit 0\n" > "$HOME/bin/hyprctl"; '
        'cp "$HOME/bin/hyprctl" "$HOME/bin/sync_okular_theme"; '
        'chmod +x "$HOME/bin/"*'
    )

    with subtest("Reboot to the original boot default"):
        activate_trial(".pre-default")
        machine.succeed(
            f"test \"$(readlink {theme_state}/current)\" = latte",
            f"test -f {theme_state}/current/gtk.css",
            f"readlink -f {home}/.config/hypr/theme.conf | grep -q '/latte.conf$'",
            f"readlink -f {home}/.config/quickshell/Theme.qml | grep -q '/Latte.qml$'",
            f"readlink -f {home}/.config/foot/theme.ini | grep -q '/latte.ini$'",
            f"grep -q '/nix/store/.*magenta.png' {home}/.config/hypr/hyprpaper.conf",
        )
        as_user(f'PATH="$HOME/bin:$PATH" DOTFILES_THEME_STATE={theme_state} toggle_theme')
        machine.succeed(
            f"test \"$(readlink {theme_state}/current)\" = mocha",
            f"readlink -f {home}/.config/hypr/theme.conf | grep -q '/mocha.conf$'",
            f"readlink -f {home}/.config/quickshell/Theme.qml | grep -q '/Mocha.qml$'",
            f"readlink -f {home}/.config/foot/theme.ini | grep -q '/mocha.ini$'",
            f"grep -q '/nix/store/.*flatppuccin_4k_macchiato.png' {home}/.config/hypr/hyprpaper.conf",
            f"test \"$(readlink {home}/dotfiles/configs/hyprland/.config/hypr/theme.conf)\" = latte.conf",
        )
        machine.shutdown()
        machine.start()
        machine.wait_for_unit("home-manager-gws.service")
        machine.succeed(
            "test ! -e /etc/rollback-generation",
            f"test ! -L {home}/.config/hypr",
            f"test ! -e {home}/.config/hypr",
        )
        paths("restore", ".pre-default")
        paths("restore", ".pre-default")
        machine.succeed(
            f"cmp {home}/.config/hypr/hyprland.lua {home}/.config/hypr.pre-default/hyprland.lua",
            f"test \"$(readlink {home}/.config/fish/config.fish)\" = ../../fish-source",
            f"test -L {home}/.config/fish/config.fish.pre-default",
        )

    with subtest("Boot the older configuration selected in GRUB"):
        activate_trial(".pre-older")
        machine.succeed(f"test \"$(readlink {theme_state}/current)\" = mocha")
        # GRUB lists the default first and the alphabetically sorted specialisations next.
        machine.succeed("${pkgs.grub2}/bin/grub-reboot 1")
        machine.shutdown()
        machine.start()
        machine.wait_for_unit("home-manager-gws.service")
        machine.succeed(
            "grep -qx older /etc/rollback-generation",
            f"test ! -L {home}/.config/fish/config.fish",
        )
        paths("restore", ".pre-older")
        paths("restore", ".pre-older")
        machine.succeed(
            f"grep -qx 'older config' {home}/.config/hypr/hyprland.lua",
          f"grep -qx 'older panel' {home}/.config/quickshell/shell.qml",
          f"test \"$(readlink {theme_state}/current)\" = mocha",
          f"readlink -f {home}/.config/foot/theme.ini | grep -q '/mocha.ini$'",
            f"grep -qx original {home}/.config/hypr.pre-older/hyprland.lua",
            f"test \"$(readlink {home}/.config/fish/config.fish)\" = ../../fish-source",
            f"test -L {home}/.config/fish/config.fish.pre-older",
        )
  '';
}
