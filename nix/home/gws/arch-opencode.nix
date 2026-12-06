{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./opencode.nix ];

  home.file.".local/bin/local-qwen".source = ../../../bins/local-qwen;
  xdg.dataFile."applications/local-qwen.desktop".source =
    ../../../configs/xdg/.local/share/applications/local-qwen.desktop;

  # Refuse identical Stow files too: they would otherwise remain unmanaged.
  home.activation.checkOpenCodeOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-opencode-targets.sh} ${lib.escapeShellArg "${config.xdg.configHome}/opencode"}
  '';
}
