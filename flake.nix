{
  description = "Personal NixOS hosts and packages";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-localsend.url = "github:NixOS/nixpkgs/1e69be93f90631933f1b6cb823bc985c152d2575";
    # Keep Java 24 available for projects that require it after its removal.
    nixpkgs-java24.url = "github:nixos/nixpkgs/nixos-25.05";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix.url = "github:Mic92/sops-nix";
    gkstack.url = "github:gakawarstone/gkstack";
    blood-nix = {
      url = "github:grisetio/blood-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ self, nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [ self.overlays.default ];
      };
      localPackages = pkgs.dotfilesPackages;
      mkInstaller =
        installerSource:
        (nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit installerSource;
            installerFont = localPackages.helvetica-255;
            target = self.nixosConfigurations.gklaptop-full-disk.config;
            trialDays = 7;
          };
          modules = [ ./nix/installer ];
        }).config.system.build.isoImage;
      mkHost =
        host:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            {
              nixpkgs.hostPlatform = system;
              nixpkgs.overlays = [ self.overlays.default ];
            }
            (./nix/hosts + "/${host}")
          ];
        };
    in
    {
      overlays.default = import ./nix/overlays { inherit inputs; };
      packages.${system} = localPackages // {
        gklaptop-iso = mkInstaller null;
        gklaptop-iso-lite = mkInstaller self.outPath;
        # opencode, blood and sops-install-secrets are here so that CI can publish them to the binary cache.
        inherit (pkgs) nixos-rebuild opencode;
        inherit (inputs.blood-nix.packages.${system}) blood;
        sops-install-secrets = self.nixosConfigurations.gklaptop.config.sops.package;
        home-manager = inputs.home-manager.packages.${system}.default;
      };
      formatter.${system} = pkgs.nixfmt-tree;
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          nixfmt
          nixfmt-tree
          ripgrep
          gnumake
          sops
          age
          ssh-to-age
          python314
        ];
      };
      checks.${system} = {
        offline-migration = import ./nix/installer/test.nix { inherit inputs pkgs system; };
      }
      // import ./nix/checks {
        inherit pkgs;
        source = self;
        packages = localPackages;
        hosts = self.nixosConfigurations;
        homes = self.homeConfigurations;
      };
      homeConfigurations."gws@arch" = inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          inputs.gkstack.homeManagerModules.default
          inputs.sops-nix.homeManagerModules.sops
          ./nix/home/gws/profiles/arch.nix
          { dotfiles.sourceInfo = self.sourceInfo; }
        ];
      };
      nixosConfigurations = {
        gklaptop = mkHost "gklaptop";
        gklaptop-full-disk = mkHost "gklaptop-full-disk";
        gkpc = mkHost "gkpc";
        vm = mkHost "vm";
      };
    };
}
