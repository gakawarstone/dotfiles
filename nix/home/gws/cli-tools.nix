{ pkgs, ... }:
{
  # Command-line tools shared by the PC and the laptop.
  home.packages = with pkgs; [
    aria2
    bat
    btop
    autoUpdating.codex
    eza
    fastfetch
    fd
    fzf
    gdu
    gh
    gitleaks
    gkpager
    gopls
    herdr
    jq
    just
    lazygit
    mistral-vibe
    nmap
    opencode
    # Provides the 7z command.
    p7zip
    pi-coding-agent
    pnpm_12
    prettier
    rclone
    ripgrep
    testgram
    tree-sitter
    typst
    unzip
    uv
    watchexec
    wget
    xh
    yazi
    yt-dlp
    zip
  ];
}
