let
  files = {
    ".codex/AGENTS.md".source = ../../../../configs/agents/AGENTS.md;
    ".codex/rules/shared.rules".source = ../../../../configs/codex/.codex/rules/shared.rules;
  };
in
{
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;
  dotfiles.mergedSettings.".codex/config.toml" = ../../../../configs/codex/shared-config.toml;
}
