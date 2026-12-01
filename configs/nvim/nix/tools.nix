{ pkgs }:

let
  inherit (pkgs) lib;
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
in
lib.makeOverridable (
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
) { }
