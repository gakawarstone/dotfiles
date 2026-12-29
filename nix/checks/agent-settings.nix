{
  pkgs,
  source,
  hosts,
  homes,
}:
let
  check =
    profile:
    let
      files = profile.home.file;
      configFiles = profile.xdg.configFile;
    in
    ''
      test -s ${files.".pi/agent/extensions/pi-greeting.ts".source}
      for file in ${files.".codex/AGENTS.md".source} ${files.".claude/CLAUDE.md".source} ${
        configFiles."opencode/AGENTS.md".source
      }; do
        cmp ${source}/configs/agents/AGENTS.md "$file"
      done
      ${pkgs.lib.concatMapStrings (name: ''
        test -s ${files.".claude/skills/${name}".source}/SKILL.md
        test ${files.".claude/skills/${name}".source} = ${files.".agents/skills/${name}".source}
      '') profile.dotfiles.sharedSkills}
      grep -Fxq "disable-model-invocation: true" ${files.".agents/skills/blast-radius".source}/SKILL.md
      grep -Fxq "  allow_implicit_invocation: false" ${
        files.".agents/skills/blast-radius".source
      }/agents/openai.yaml
    '';
in
pkgs.runCommand "agent-settings"
  {
    nativeBuildInputs = [ (pkgs.python3.withPackages (packages: [ packages.tomlkit ])) ];
  }
  ''
    ${check homes."gws@arch".config}
    ${check hosts.gklaptop.config.home-manager.users.gws}
    ${check hosts.gkpc.config.home-manager.users.gws}
    for launcher in ${homes."gws@arch".config.home.file.".local/bin/local-qwen-pi".source} \
      ${hosts.gkpc.config.home-manager.users.gws.home.file.".local/bin/local-qwen-pi".source}; do
      test -x "$launcher"
      grep -Fxq 'pi_bin="${pkgs.pi-coding-agent}/bin/pi"' "$launcher"
    done
    # The tests skip themselves without tomlkit.
    python3 -B -c 'import tomlkit'
    python3 -B ${source}/tests/test_merge_settings.py
    touch "$out"
  ''
