{
  config,
  lib,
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

  checkout = "${config.home.homeDirectory}/dotfiles/configs/nvim";
  # Keeps the plugins and history already stored under this app name.
  standaloneName = "nvim-nix-trial";

  nvim = pkgs.writeShellScriptBin "nvim" ''
    export NVIM_NIX=1
    exec "${pkgs.neovim}/bin/nvim" "$@"
  '';

  standaloneNvim = pkgs.writeShellScript "gakawarstone-nvim" ''
    export NVIM_APPNAME=${standaloneName}
    export PATH="${lib.makeBinPath languageTools}:$PATH"
    exec "${nvim}/bin/nvim" "$@"
  '';

  profileNvim = pkgs.writeShellScript "gakawarstone-nvim" ''
    export PATH="${config.home.path}/bin:$PATH"
    exec "${config.home.path}/bin/nvim" "$@"
  '';
in
{
  # Arch has its own compiler and Git, which the language tools must not shadow.
  # Its configuration is the editable checkout, so lazy.nvim can write the lockfile.
  options.dotfiles.nvim.standalone = lib.mkEnableOption "Neovim with private tools and the editable configuration";

  config = lib.mkMerge [
    {
      home.file.".local/bin/nvim".source =
        if config.dotfiles.nvim.standalone then standaloneNvim else profileNvim;
    }
    (lib.mkIf config.dotfiles.nvim.standalone {
      xdg.configFile.${standaloneName}.source = config.lib.file.mkOutOfStoreSymlink checkout;
      dotfiles.protectedFiles = [ ".config/${standaloneName}" ];
      home.activation.checkNvimSource = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        if [[ ! -f ${lib.escapeShellArg checkout}/init.lua ]]; then
          errorEcho ${lib.escapeShellArg "nvim: local configuration source is missing: ${checkout}"}
          exit 1
        fi
      '';
    })
    (lib.mkIf (!config.dotfiles.nvim.standalone) {
      home.packages = [ nvim ] ++ baseTools ++ languageTools;
      xdg.configFile."nvim".source = ../../../configs/nvim;
    })
  ];
}
