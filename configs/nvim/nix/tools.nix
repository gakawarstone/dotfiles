{ pkgs }:

pkgs.buildEnv {
  name = "nvim-tools";
  paths = with pkgs; [
    clang-tools
    elmPackages.elm
    elmPackages.elm-format
    elmPackages.elm-language-server
    emmet-language-server
    go
    gopls
    (pkgs.kotlin-lsp or kotlin-language-server)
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
}
