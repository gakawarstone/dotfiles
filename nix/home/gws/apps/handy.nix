# Offline dictation. Hyprland starts Handy and owns its shortcuts.
{ pkgs, ... }:
let
  data = ".local/share/com.pais.handy";
  # Detects Russian, German and English itself and is also fast without a GPU.
  model = pkgs.fetchurl {
    name = "parakeet-ultra-Q8_0.gguf";
    url = "https://huggingface.co/handy-computer/parakeet-ultra-gguf/resolve/39eeb55181f0d354fd934f06e92fd8d5037fed8e/parakeet-ultra-Q8_0.gguf";
    hash = "sha256-AHpZdh6SWHefGJ3zlrUNErg7tbeeZt9LlVwjDS8qClk=";
  };
  engine = pkgs.writeShellApplication {
    name = "dictation-engine";
    runtimeInputs = [ pkgs.libnotify ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${../../../../bins/dictation-engine} "$@"
    '';
  };
in
{
  home.packages = [
    pkgs.handy
    engine
  ];

  # Handy recognizes the model by its file name.
  home.file."${data}/models/${model.name}".source = model;

  # Pastes OpenAI's text instead of the local one after `dictation-engine toggle`.
  home.file."${data}/hooks/transcription".source = pkgs.writeShellScript "transcription" ''
    exec ${engine}/bin/dictation-engine hook
  '';

  # Handy keeps its other settings in the same file.
  dotfiles.mergedSettings."${data}/settings_store.json" =
    ../../../../configs/handy/shared-settings.json;
}
