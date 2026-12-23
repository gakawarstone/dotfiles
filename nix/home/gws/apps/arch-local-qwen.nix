{ pkgs, ... }:
{
  home.file.".local/bin/local-qwen".source = ../../../../bins/local-qwen;
  home.file.".local/bin/local-qwen-load".source = "${pkgs.local-qwen-loader}/bin/local-qwen-load";
  xdg.dataFile."applications/local-qwen.desktop".source =
    ../../../../configs/xdg/.local/share/applications/local-qwen.desktop;
}
