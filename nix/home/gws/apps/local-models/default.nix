{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.dotfiles.localModels) remoteHost;
  remote = remoteHost != null;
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

  piLauncher = pkgs.replaceVarsWith {
    src = ../../../../../bins/local-qwen-pi;
    isExecutable = true;
    replacements.pi = lib.getExe' pkgs.pi-coding-agent "pi";
  };

  # The tunnel runs while at least one of these scopes exists.
  launcher =
    name: script:
    if remote then
      pkgs.writeShellScript name ''
        exec systemd-run --user --scope --quiet --collect \
          --property=Wants=local-qwen-tunnel.service \
          --property=After=local-qwen-tunnel.service \
          -- ${script} "$@"
      ''
    else
      script;

  tunnel = {
    Unit = {
      Description = "SSH tunnel to the Qwen server on ${remoteHost}";
      StopWhenUnneeded = true;
      StartLimitIntervalSec = 0;
    };
    Service = {
      Type = "exec";
      ExecStart = lib.concatStringsSep " " [
        (lib.getExe' pkgs.openssh "ssh")
        "-N -L 127.0.0.1:${toString models.qwen.port}:127.0.0.1:${toString models.qwen.port}"
        "-o BatchMode=yes -o ExitOnForwardFailure=yes -o ConnectTimeout=5"
        # Notice a lost connection, for example after the laptop slept.
        "-o ServerAliveInterval=5 -o ServerAliveCountMax=3"
        remoteHost
      ];
      Restart = "always";
      # Reconnecting is not a failure to report.
      RestartMode = "direct";
      RestartSec = 2;
      # ssh also exits with 255 when systemd stops it.
      SuccessExitStatus = 255;
    };
  };
in
{
  options.dotfiles.localModels.remoteHost = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = ''
      SSH host that runs the models. The launchers start the server there and
      reach it through a tunnel. By default, the models run on this machine.
    '';
  };

  config = {
    assertions = [
      {
        assertion = lib.allUnique ports;
        message = "Each model in local-models/models.nix needs its own port.";
      }
    ];

    home.file.".local/bin/local-qwen".source = launcher "local-qwen" ../../../../../bins/local-qwen;
    home.file.".local/bin/local-qwen-pi".source = launcher "local-qwen-pi" piLauncher;
    home.file.".local/bin/local-qwen-server".source =
      if remote then
        pkgs.replaceVarsWith {
          src = ../../../../../bins/local-qwen-server-remote;
          isExecutable = true;
          replacements.host = remoteHost;
        }
      else
        ../../../../../bins/local-qwen-server;
    xdg.dataFile."applications/local-qwen.desktop".source =
      ../../../../../configs/xdg/.local/share/applications/local-qwen.desktop;
    xdg.dataFile."applications/local-qwen-pi.desktop".source =
      ../../../../../configs/xdg/.local/share/applications/local-qwen-pi.desktop;

    dotfiles.mergedSettings = {
      ".pi/agent/models.json" = ../../../../../configs/pi/local-models.json;
    }
    // lib.optionalAttrs remote {
      # The PC gets all shared settings from arch-pi.nix.
      ".pi/agent/settings.json" = pkgs.writeText "pi-settings.json" (
        builtins.toJSON {
          inherit (lib.importJSON ../../../../../configs/pi/shared-settings.json) compaction theme;
        }
      );
    };

    systemd.user.services =
      if remote then
        { local-qwen-tunnel = tunnel; }
      else
        lib.mapAttrs' (name: model: lib.nameValuePair "local-${name}" (service model)) models;
  };
}
