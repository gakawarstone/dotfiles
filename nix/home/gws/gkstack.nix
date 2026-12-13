{
  config,
  lib,
  pkgs,
  ...
}:
{
  programs.gkstack.enable = true;

  # Protect unmanaged skills even on hosts with Home Manager backups enabled.
  home.activation.checkGkstackSkillTargets = lib.mkIf (config.programs.gkstack.skills != [ ]) (
    lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      ${pkgs.bash}/bin/bash ${./check-shared-skill-targets.sh} ${lib.escapeShellArgs config.programs.gkstack.skills}
    ''
  );
}
