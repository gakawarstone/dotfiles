{ config, lib, ... }:
let
  sourceDir = ../../../../configs/opencode/.config/opencode;
  files = {
    "opencode/AGENTS.md".source = ../../../../configs/agents/AGENTS.md;
    "opencode/opencode.json".source = sourceDir + /opencode.json;
    "opencode/strict-shell.md".text = ''
      In OpenCode's `strict` agent, prefer the built-in read, glob, and grep tools for inspecting files.
      For a directory name search, set the shell tool's `workdir` to the search root and use:

      ```sh
      find . -maxdepth 6 -type d | grep -Ei -- '/(name1|name2)$'
      ```

      Use the directory names you need, escaping any regular expression metacharacters in them. Choose a
      single-digit depth for the search. If needed, put `2>/dev/null` immediately after `-type d`.
    '';
    "opencode/plugins/herdr-agent.js".source = sourceDir + /plugins/herdr-agent.js;
    "opencode/plugins/herdr-pane-title.js".source = sourceDir + /plugins/herdr-pane-title.js;
    "opencode/plugins/wakatime.js".source = sourceDir + /plugins/wakatime.js;
  };
in
{
  xdg.configFile = files;
  dotfiles.protectedFiles = lib.optionals config.dotfiles.protectStowFiles (
    map (name: ".config/${name}") (builtins.attrNames files)
  );
}
