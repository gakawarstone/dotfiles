{ pkgs, ... }:
{
  # Command-line tools shared by the PC and the laptop.
  home.packages = with pkgs; [
    bat
    btop
    autoUpdating.codex
    fd
    gkpager
    gopls
    herdr
    jq
    lazygit
    mistral-vibe
    opencode
    pi-coding-agent
    prettier
    testgram
    tree-sitter
    typst
    uv
    watchexec
    yazi
  ];
}
