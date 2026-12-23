{ pkgs, ... }:
{
  # Command-line tools shared by the PC and the laptop.
  home.packages = with pkgs; [
    codex-bin
    gkpager
    gopls
    mistral-vibe
    pi-coding-agent
    prettier
    testgram
    tree-sitter
    typst
    yazi
  ];
}
