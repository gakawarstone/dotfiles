{
  description = "Personal NixOS hosts and packages";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-localsend.url = "github:NixOS/nixpkgs/1e69be93f90631933f1b6cb823bc985c152d2575";
    # Keep Java 24 available for projects that require it after its removal.
    nixpkgs-java24.url = "github:nixos/nixpkgs/nixos-25.05";
    sops-nix.url = "github:Mic92/sops-nix";
    nvim = {
      url = "github:gakawarstone/nvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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
        inherit (pkgs) nixos-rebuild;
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
      checks.${system} = import ./nix/checks {
        inherit pkgs;
        source = self;
        packages = localPackages;
        hosts = self.nixosConfigurations;
        homes = self.homeConfigurations;
      };
      homeConfigurations."gws@arch" = inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = {
          nvimSource = inputs.nvim;
        };
        modules = [
          inputs.gkstack.homeManagerModules.default
          inputs.sops-nix.homeManagerModules.sops
          ./nix/home/gws/profiles/arch.nix
        ];
      };
      nixosConfigurations = {
        gklaptop = mkHost "gklaptop";
        vm = mkHost "vm";
      };
    };
}
