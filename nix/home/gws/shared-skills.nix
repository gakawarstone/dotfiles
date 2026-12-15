{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Only directories in skills/ are active; skills-disabled/ is never scanned.
  localNames = builtins.attrNames (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir skills)
  );
  skills = ../../../configs/agents/.agents/skills;
  names = localNames ++ config.programs.gkstack.skills;
in
{
  programs.gkstack = {
    enable = true;
    skills = [
      "grilling"
      "to-tasks"
      "typst"
      "unslop"
      "wizard"
    ];
  };

  home.file = lib.genAttrs' localNames (
    name: lib.nameValuePair ".agents/skills/${name}" { source = skills + "/${name}"; }
  );

  # Do not let Stow's folded directory links or HM's backup policy move local skills.
  home.activation.checkSharedSkillTargets = lib.mkIf (names != [ ]) (
    lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      ${pkgs.bash}/bin/bash ${./check-shared-skill-targets.sh} ${lib.escapeShellArgs names}
    ''
  );
}
