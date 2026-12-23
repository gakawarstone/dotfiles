{ lib, pkgs, ... }:
{
  home.file.".local/bin/local-qwen".source = ../../../../bins/local-qwen;
  home.file.".local/bin/local-qwen-pi".source = ../../../../bins/local-qwen-pi;
  home.file.".local/bin/local-qwen-server".source = ../../../../bins/local-qwen-server;
  xdg.dataFile."applications/local-qwen.desktop".source =
    ../../../../configs/xdg/.local/share/applications/local-qwen.desktop;
  xdg.dataFile."applications/local-qwen-pi.desktop".source =
    ../../../../configs/xdg/.local/share/applications/local-qwen-pi.desktop;

  # Started on demand by local-qwen-server. The model files are not managed here:
  # they come from huggingface.co/lmstudio-community/Qwen4-35B-A3B-GGUF.
  systemd.user.services.local-qwen = {
    Unit = {
      Description = "llama.cpp server for the local Qwen model";
      StartLimitIntervalSec = 60;
      StartLimitBurst = 3;
    };
    Service = {
      ExecStart = lib.concatStringsSep " " [
        (lib.getExe pkgs.llama-cpp-cuda)
        "--model %h/.local/share/llama/models/Qwen4-35B-A3B-Q4_K_M.gguf"
        "--mmproj %h/.local/share/llama/models/mmproj-Qwen4-35B-A3B-BF16.gguf"
        # OpenCode and pi look for this name on the LM Studio port.
        "--alias qwen/qwen4-35b-a3b"
        "--host 127.0.0.1 --port 1234"
        # Keep websites open in a browser from reading the API.
        "--cors-origins localhost --no-ui"
        "--ctx-size 32768 --parallel 1 --flash-attn on --jinja"
        # Fill free VRAM, keep the other MoE experts in RAM, and leave room for the desktop.
        "--fit on --fit-target 1536"
        "--spec-type draft-mtp --spec-draft-n-max 2"
        # Free RAM and VRAM after 15 minutes without requests.
        "--sleep-idle-seconds 900"
      ];
      Restart = "on-failure";
      RestartSec = 1;
    };
  };
}
