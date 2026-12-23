{ config, lib, ... }:
let
  # Claude Code reads personal skills only from ~/.claude/skills.
  skills = lib.genAttrs' config.dotfiles.sharedSkills (
    name:
    lib.nameValuePair ".claude/skills/${name}" {
      source = config.home.file.".agents/skills/${name}".source;
    }
  );
  files = skills // {
    ".claude/CLAUDE.md".source = ../../../../configs/agents/AGENTS.md;
  };
in
{
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;
  dotfiles.mergedSettings.".claude/settings.json" = ../../../../configs/claude/shared-settings.json;
}
