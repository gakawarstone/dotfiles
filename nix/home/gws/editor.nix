{
  config,
  nvimSource,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    (writeShellScriptBin "nvim" ''
      export NVIM_NIX=1
      exec "${pkgs.neovim}/bin/nvim" "$@"
    '')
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
    elmPackages.elm
    elmPackages.elm-format
    elmPackages.elm-language-server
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
    rust-analyzer
    stylua
    tailwindcss-language-server
    typescript-language-server
  ];

  # Use the IntelliJ launcher and allow time for ktlint startup.
  xdg.configFile."nvim".source = pkgs.applyPatches {
    name = "nvim-config";
    src = nvimSource;
    patches = [ ./nvim-kotlin.patch ];
  };

  home.file.".local/bin/nvim".source = pkgs.writeShellScript "gakawarstone-nvim" ''
    export PATH="${config.home.path}/bin:$PATH"
    exec "${config.home.path}/bin/nvim" "$@"
  '';
}
