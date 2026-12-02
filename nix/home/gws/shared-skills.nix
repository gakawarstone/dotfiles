{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Only directories in skills/ are active; skills-disabled/ is never scanned.
  names = builtins.attrNames (
    lib.filterAttrs (
      name: type: type == "directory" && !(builtins.elem name config.dotfiles.sharedSkills.exclude)
    ) (builtins.readDir skills)
  );
  skills = ../../../configs/agents/.agents/skills;
in
{
  options.dotfiles.sharedSkills.exclude = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Names of shared skill directories whose paths this module leaves unmanaged.";
  };

  config = {
    home.file = lib.genAttrs' names (
      name: lib.nameValuePair ".agents/skills/${name}" { source = skills + "/${name}"; }
    );

    # Do not let Stow's folded directory links or HM's backup policy move local skills.
    home.activation.checkSharedSkillTargets = lib.mkIf (names != [ ]) (
      lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        ${pkgs.bash}/bin/bash ${./check-shared-skill-targets.sh} ${lib.escapeShellArgs names}
      ''
    );
  };
}
