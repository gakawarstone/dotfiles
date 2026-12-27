{
  config,
  lib,
  nvimSource,
  pkgs,
  ...
}:
let
  baseTools = with pkgs; [
    curl
    fd
    gcc
    git
    gnumake
    lazygit
    ripgrep
    unzip
    wakatime-cli
  ];

  languageTools = with pkgs; [
    clang-tools
    elmPackages.elm
    elmPackages.elm-format
    elmPackages.elm-language-server
    emmet-language-server
    gopls
    kotlin-lsp
    ktlint
    lua-language-server
    marksman
    nil
    nixfmt
    prettier
    pyright
    ruff
    unstableLanguages.rust-analyzer # Matches the version of rustc.
    stylua
    tailwindcss-language-server
    tree-sitter
    typescript-language-server
    vscode-langservers-extracted
    yamlfmt
  ];

  # Use the IntelliJ launcher and allow time for ktlint startup.
  nvimConfig = pkgs.applyPatches {
    name = "nvim-config";
    src = nvimSource;
    patches = [ ./nvim-kotlin.patch ];
  };

  nvim = pkgs.writeShellScriptBin "nvim" ''
    export NVIM_NIX=1
    exec "${pkgs.neovim}/bin/nvim" "$@"
  '';

  # Keeps the plugins and history already stored under this app name.
  standaloneNvim = pkgs.writeShellScript "gakawarstone-nvim" ''
    export NVIM_APPNAME=nvim-nix-trial
    export PATH="${lib.makeBinPath languageTools}:$PATH"
    exec "${nvim}/bin/nvim" -u "${nvimConfig}/init.lua" "$@"
  '';

  profileNvim = pkgs.writeShellScript "gakawarstone-nvim" ''
    export PATH="${config.home.path}/bin:$PATH"
    exec "${config.home.path}/bin/nvim" "$@"
  '';
in
{
  # Arch has its own compiler and Git, and ~/.config/nvim there is a
  # working checkout. Neither may be shadowed or replaced.
  options.dotfiles.nvim.standalone = lib.mkEnableOption "Neovim with private tools and configuration";

  config = lib.mkMerge [
    {
      home.file.".local/bin/nvim".source =
        if config.dotfiles.nvim.standalone then standaloneNvim else profileNvim;
    }
    (lib.mkIf (!config.dotfiles.nvim.standalone) {
      home.packages = [ nvim ] ++ baseTools ++ languageTools;
      xdg.configFile."nvim".source = nvimConfig;
    })
  ];
}
