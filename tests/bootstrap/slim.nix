# Used only by tests/bootstrap/run.sh. Keeps every file, link, check and
# activation step of the Arch profile, and drops the large packages.
{ lib, pkgs, ... }:
let
  stub = name: pkgs.writeShellScriptBin name "exit 0";
in
{
  home.packages = lib.mkForce [
    pkgs.fish
    pkgs.starship
    pkgs.zoxide
  ];
  dbus.packages = lib.mkForce [ ];
  dotfiles.webApps.heliumCommand = lib.getExe (stub "helium");
  # Keep the managed link without downloading the 707 MiB dictation model.
  home.file.".local/share/com.pais.handy/models/parakeet-ultra-Q8_0.gguf".source = lib.mkForce (
    pkgs.writeText "parakeet-ultra-Q8_0.gguf" ""
  );
  # The container has no graphical session to start hypridle.
  systemd.user.services.hypridle.Service.ExecStart = lib.mkForce (lib.getExe (stub "hypridle"));
  # These are compiled from source, which would take CI most of its time.
  programs.mpv.enable = lib.mkForce false;
  xdg.configFile."mpv/scripts/sponsorblock.so".source = lib.mkForce (
    lib.getExe (stub "sponsorblock")
  );
  xdg.dataFile."applications/localsend.desktop".source = lib.mkForce (lib.getExe (stub "localsend"));
  home.file.".local/bin/nvim".source = lib.mkForce (lib.getExe (stub "nvim"));
  home.file.".local/bin/claude".source = lib.mkForce (lib.getExe (stub "claude"));
  home.file.".local/bin/Telegram".source = lib.mkForce (lib.getExe (stub "Telegram"));
  home.file.".local/bin/telegram-desktop".source = lib.mkForce (lib.getExe (stub "Telegram"));
  systemd.user.services.local-qwen.Service.ExecStart = lib.mkForce (lib.getExe (stub "llama-server"));
}
