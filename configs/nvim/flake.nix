{
  description = "Neovim configuration with NixOS-compatible runtime dependencies";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      configSource = lib.cleanSourceWith {
        src = ./.;
        filter =
          path: _:
          let
            name = baseNameOf path;
          in
          name != ".git" && name != ".tasks";
      };

      perSystem = lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          catalog = with pkgs; {
            inherit
              clang-tools
              emmet-language-server
              go
              gopls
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
              ;
            inherit (elmPackages) elm elm-format elm-language-server;
            kotlin-language-server = pkgs.kotlin-lsp or pkgs.kotlin-language-server;
          };
          availableTools = builtins.attrNames catalog;

          nvim-tools = lib.makeOverridable (
            {
              include ? null,
              exclude ? [ ],
            }:
            let
              requested = if include == null then availableTools else include;
              unknown = lib.subtractLists availableTools (lib.unique (requested ++ exclude));
              selected = lib.subtractLists exclude (lib.unique requested);
            in
            if unknown != [ ] then
              throw "nvim-tools: unknown tool(s): ${lib.concatStringsSep ", " unknown}"
            else
              pkgs.buildEnv {
                name = "nvim-tools";
                paths = map (name: catalog.${name}) selected;
                pathsToLink = [ "/bin" ];
                passthru = { inherit availableTools; };
              }
          ) { };

          withRuntimePackages =
            build:
            lib.makeOverridable (
              {
                tools ? nvim-tools,
              }:
              build (
                with pkgs;
                [
                  neovim
                  tools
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
                ]
              )
            ) { };

          editor = withRuntimePackages (
            runtimeInputs:
            pkgs.writeShellApplication {
              name = "nvim";
              inherit runtimeInputs;
              text = ''
                export NVIM_APPNAME=gakawarstone-nvim
                export NVIM_NIX=1
                exec ${pkgs.neovim}/bin/nvim -u "${configSource}/init.lua" "$@"
              '';
            }
          );
        in
        {
          packages = {
            inherit nvim-tools;
            default = editor;
          };

          apps.default = {
            type = "app";
            program = "${editor}/bin/nvim";
            meta.description = "Launch the Neovim configuration";
          };

          devShells.default = withRuntimePackages (
            packages:
            pkgs.mkShell {
              inherit packages;
              NVIM_NIX = "1";
            }
          );
        }
      );
    in
    {
      packages = lib.mapAttrs (_: outputs: outputs.packages) perSystem;
      apps = lib.mapAttrs (_: outputs: outputs.apps) perSystem;
      devShells = lib.mapAttrs (_: outputs: outputs.devShells) perSystem;
    };
}
