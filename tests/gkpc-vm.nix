# Boots the complete configuration of the work PC in a VM and logs in to the desktop.
# Run from the repository root on a machine with KVM and 10 GB of free memory:
#   nix build -L --impure --file tests/gkpc-vm.nix --out-link /tmp/gkpc-vm
# The output has screenshots. The VM has no NVIDIA card, Bluetooth or second monitor.
let
  flake = builtins.getFlake (toString ../.);
  inputs = flake.inputs // {
    self = flake;
  };
  inherit (inputs.nixpkgs) lib;
  pkgs = import inputs.nixpkgs {
    system = "x86_64-linux";
    config.allowUnfree = true;
    overlays = [ flake.overlays.default ];
  };
  secrets = flake.nixosConfigurations.gkpc.config.sops.secrets;

  # The real secrets need a real key. These have the same names and formats, and
  # a throwaway SSH host key decrypts them the way it does on the PC.
  fixtures =
    pkgs.runCommand "gkpc-test-secrets"
      {
        nativeBuildInputs = [
          pkgs.openssh
          pkgs.sops
          pkgs.ssh-to-age
        ];
      }
      ''
        mkdir "$out"
        ssh-keygen -q -t ed25519 -N "" -C test -f "$out/host-key"
        export SOPS_AGE_RECIPIENTS=$(ssh-to-age < "$out/host-key.pub")
        printf '[user]\n  name = Test\n  email = test@example.org\n' > plain
        printf '{"username": "oauth2", "token": "test"}' > plain.json
        ${lib.concatMapStrings (secret: ''
          sops encrypt --input-type ${secret.format} --output-type ${secret.format} \
            ${if secret.format == "json" then "plain.json" else "plain"} > "$out/${secret.name}"
        '') (lib.attrValues secrets)}
      '';
in
pkgs.testers.runNixOSTest {
  name = "gkpc-vm";
  node.specialArgs = { inherit inputs; };
  node.pkgsReadOnly = false;

  nodes.machine =
    { lib, ... }:
    {
      imports = [ ../nix/hosts/gkpc ];
      nixpkgs.overlays = [ flake.overlays.default ];

      virtualisation = {
        cores = 6;
        memorySize = 8192;
        diskSize = 8192;
        resolution = {
          x = 1920;
          y = 1080;
        };
        qemu.options = [
          "-vga none"
          "-device virtio-gpu-pci,xres=1920,yres=1080"
        ];
      };

      # The VM module replaces the driver. Keep its libraries and kernel modules.
      services.xserver.videoDrivers = lib.mkOverride 5 [ "nvidia" ];

      # For the check of the Waydroid network without Android.
      environment.systemPackages = [
        (pkgs.runCommand "network-clients" { } ''
          mkdir -p "$out/bin"
          ln -s ${lib.getExe pkgs.busybox} "$out/bin/udhcpc"
          ln -s ${lib.getExe pkgs.busybox} "$out/bin/nslookup"
        '')
      ];

      users.users.gws.password = "test";
      sops.secrets = lib.mapAttrs (name: _: { sopsFile = lib.mkForce "${fixtures}/${name}"; }) secrets;
      systemd.tmpfiles.rules = [ "d /home/gws 0700 gws users -" ];

      # The key must exist before the first activation, as after the installation.
      system.activationScripts.testHostKey = {
        deps = [ "etc" ];
        text = ''
          install -Dm600 ${fixtures}/host-key /etc/ssh/ssh_host_ed25519_key
          install -Dm644 ${fixtures}/host-key.pub /etc/ssh/ssh_host_ed25519_key.pub
        '';
      };
      system.activationScripts.setupSecrets.deps = [ "testHostKey" ];

      # The desktop links to an editable checkout.
      systemd.services.test-checkout = {
        requiredBy = [ "home-manager-gws.service" ];
        before = [ "home-manager-gws.service" ];
        serviceConfig = {
          Type = "oneshot";
          User = "gws";
          RemainAfterExit = true;
        };
        script = "cp -r --no-preserve=mode,ownership ${flake} ~/dotfiles && chmod -R u+x ~/dotfiles/{bins,scripts,configs}";
      };
    };

  testScript = builtins.readFile ./gkpc-vm.py;
}
