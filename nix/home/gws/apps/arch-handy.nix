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
in
{
  home.packages = [ pkgs.handy ];

  # Handy recognizes the model by its file name.
  home.file."${data}/models/${model.name}".source = model;

  # Handy keeps its other settings in the same file.
  dotfiles.mergedSettings."${data}/settings_store.json" =
    ../../../../configs/handy/shared-settings.json;
}
