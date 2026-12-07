{
  config,
  lib,
  pkgs,
  ...
}:
let
  localQwenLoader = pkgs.callPackage ../../../packages/local-qwen-loader { };
in
{
  imports = [ ./opencode.nix ];

  home.file.".local/bin/local-qwen".source = ../../../bins/local-qwen;
  home.file.".local/bin/local-qwen-load".source = "${localQwenLoader}/bin/local-qwen-load";
  xdg.dataFile."applications/local-qwen.desktop".source =
    ../../../configs/xdg/.local/share/applications/local-qwen.desktop;

  # Refuse identical Stow files too: they would otherwise remain unmanaged.
  home.activation.checkOpenCodeOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-opencode-targets.sh} ${lib.escapeShellArg "${config.xdg.configHome}/opencode"}
  '';
}
