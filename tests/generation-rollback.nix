# make rollback on a real NixOS, offline and without a flake to evaluate.
# Run from the repository root with nix build --no-link --impure --file tests/generation-rollback.nix.
let
  inherit ((builtins.getFlake (toString ../.)).inputs) nixpkgs;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
in
pkgs.testers.runNixOSTest {
  name = "generation-rollback";

  nodes.machine = {
    virtualisation.useBootLoader = true;
    boot.loader.grub.enable = true;
    system.switch.enable = true;
    networking.hostName = "gklaptop";
    security.sudo.wheelNeedsPassword = false;
    users.users.gws = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
    };
    environment.systemPackages = [
      pkgs.gnumake
      pkgs.nvd
    ];
    environment.etc = {
      "dotfiles/nix".source = ../nix;
      "dotfiles/scripts".source = ../scripts;
      "dotfiles/Makefile".source = ../Makefile;
    };
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    specialisation.newer.configuration.environment.etc.newer.text = "newer\n";
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed(
        "cp -rL /etc/dotfiles /home/gws/dotfiles",
        "nix-env -p /nix/var/nix/profiles/system --set $(readlink -f /run/current-system)",
        "nix-env -p /nix/var/nix/profiles/system --set $(readlink -f /run/current-system/specialisation/newer)",
        "/nix/var/nix/profiles/system/bin/switch-to-configuration switch",
        "test -e /etc/newer",
    )
    number = machine.succeed("readlink /nix/var/nix/profiles/system")
    rollback = "su - gws -c 'make -C ~/dotfiles rollback 2>&1'"
    print(machine.succeed(rollback))
    machine.succeed("test ! -e /etc/newer")
    assert machine.succeed("readlink /nix/var/nix/profiles/system") != number
    assert "no earlier generation" in machine.fail(rollback)
  '';
}
