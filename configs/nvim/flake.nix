{
  description = "Neovim configuration with NixOS-compatible runtime dependencies";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      configSource = nixpkgs.lib.cleanSourceWith {
        src = ./.;
        filter =
          path: type:
          let
            name = baseNameOf path;
          in
          name != ".git" && name != ".tasks";
      };
      corePackages =
        pkgs: with pkgs; [
          curl
          fd
          gcc
          git
          gnumake
          lazygit
          nodejs
          ripgrep
          tree-sitter
          unzip
          wakatime-cli
        ];
      withTools =
        system: make:
        nixpkgs.lib.makeOverridable (
          {
            tools ? self.packages.${system}.nvim-tools,
          }:
          make tools
        ) { };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          nvim-tools = pkgs.buildEnv {
            name = "nvim-tools";
            paths = with pkgs; [
              clang-tools
              elmPackages.elm
              elmPackages.elm-format
              elmPackages.elm-language-server
              emmet-language-server
              go
              gopls
              kotlin-language-server
              ktlint
              lua-language-server
              marksman
              nil
              nixfmt
              prettier
              pyright
              ruff
              rust-analyzer
              rustfmt
              stylua
              tailwindcss-language-server
              typescript-language-server
              vscode-langservers-extracted
              yamlfmt
            ];
            pathsToLink = [ "/bin" ];
          };

          default = withTools system (
            tools:
            pkgs.writeShellApplication {
              name = "nvim";
              runtimeInputs = [
                pkgs.neovim
                tools
              ]
              ++ corePackages pkgs;
              text = ''
                export NVIM_APPNAME=gakawarstone-nvim
                export NVIM_NIX=1
                exec ${pkgs.neovim}/bin/nvim -u "${configSource}/init.lua" "$@"
              '';
            }
          );
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/nvim";
          meta.description = "Launch the Neovim configuration";
        };
      });

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = withTools system (
            tools:
            pkgs.mkShell {
              packages = [
                pkgs.neovim
                tools
              ]
              ++ corePackages pkgs;
              NVIM_NIX = "1";
            }
          );
        }
      );
    };
}
