{ pkgs, ... }:
let
  # p7zip cannot open RAR archives. Scripts and PortProton call the program 7z.
  sevenZip = pkgs.runCommand "7z" { } ''
    mkdir -p "$out/bin"
    ln -s ${pkgs.lib.getExe pkgs._7zz-rar} "$out/bin/7z"
  '';
in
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
    jq
    just
    key-backup
    lazygit
    mistral-vibe
    nmap
    opencode
    pi-coding-agent
    pnpm_12
    prettier
    rclone
    ripgrep
    sevenZip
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
