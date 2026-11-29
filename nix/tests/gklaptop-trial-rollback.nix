# Run from the repository root with nix build --no-link --impure --file nix/tests/gklaptop-trial-rollback.nix.
let
  inherit ((builtins.getFlake (toString ../..)).inputs) nixpkgs home-manager;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
in
pkgs.testers.runNixOSTest {
  name = "gklaptop-trial-rollback";

  nodes.machine = { pkgs, ... }: {
    imports = [ home-manager.nixosModules.home-manager ];
    virtualisation.useBootLoader = true;
    boot.loader.grub.enable = true;

    users.users.gws.isNormalUser = true;
    home-manager.useUserPackages = true;
    home-manager.users.gws.home.stateVersion = "26.05";

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "trial-home-paths" (builtins.readFile ../../scripts/trial-home-paths.sh))
    ];

    specialisation.older.configuration = {
      environment.etc."rollback-generation".text = "older\n";
      home-manager.users.gws.xdg.configFile.hypr.source =
        pkgs.writeTextDir "hyprland.lua" "older config\n";
    };

    specialisation.trial.configuration = {
      environment.etc."rollback-generation".text = "trial\n";
      home-manager.users.gws.xdg.configFile = {
        hypr.source = pkgs.writeTextDir "hyprland.lua" "trial config\n";
        "fish/config.fish".text = "trial fish\n";
      };
    };
  };

  testScript = ''
    import shlex

    home = "/home/gws"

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
            f"grep -qx 'trial config' {home}/.config/hypr/hyprland.lua",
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

    with subtest("Reboot to the original boot default"):
        activate_trial(".pre-default")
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
            f"grep -qx original {home}/.config/hypr.pre-older/hyprland.lua",
            f"test \"$(readlink {home}/.config/fish/config.fish)\" = ../../fish-source",
            f"test -L {home}/.config/fish/config.fish.pre-older",
        )
  '';
}
