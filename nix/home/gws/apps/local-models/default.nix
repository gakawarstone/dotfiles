{ lib, pkgs, ... }:
let
  models = import ./models.nix;
  ports = lib.mapAttrsToList (_: model: model.port) models;

  # Started on demand. `make models` puts the files in this directory.
  service = model: {
    Unit = {
      Description = "llama.cpp server for the local ${model.title} model";
      StartLimitIntervalSec = 60;
      StartLimitBurst = 3;
    };
    Service = {
      ExecStart = lib.concatStringsSep " " (
        [
          (lib.getExe pkgs.llama-cpp-cuda)
          "--model %h/.local/share/llama/models/${model.model.name}"
        ]
        ++ lib.optional (model ? mmproj) "--mmproj %h/.local/share/llama/models/${model.mmproj.name}"
        ++ [
          "--alias ${model.alias}"
          "--host 127.0.0.1 --port ${toString model.port}"
          # Keep websites open in a browser from reading the API.
          "--cors-origins localhost --no-ui"
        ]
        ++ model.args
        # Free RAM and VRAM after 15 minutes without requests.
        ++ [ "--sleep-idle-seconds 900" ]
      );
      Restart = "on-failure";
      RestartSec = 1;
    };
  };
in
{
  assertions = [
    {
      assertion = lib.allUnique ports;
      message = "Each model in local-models/models.nix needs its own port.";
    }
  ];

  home.file.".local/bin/local-qwen".source = ../../../../../bins/local-qwen;
  home.file.".local/bin/local-qwen-pi".source = pkgs.replaceVarsWith {
    src = ../../../../../bins/local-qwen-pi;
    isExecutable = true;
    replacements.pi = lib.getExe' pkgs.pi-coding-agent "pi";
  };
  home.file.".local/bin/local-qwen-server".source = ../../../../../bins/local-qwen-server;
  xdg.dataFile."applications/local-qwen.desktop".source =
    ../../../../../configs/xdg/.local/share/applications/local-qwen.desktop;
  xdg.dataFile."applications/local-qwen-pi.desktop".source =
    ../../../../../configs/xdg/.local/share/applications/local-qwen-pi.desktop;

  systemd.user.services = lib.mapAttrs' (
    name: model: lib.nameValuePair "local-${name}" (service model)
  ) models;
}
