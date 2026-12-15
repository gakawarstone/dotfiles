{
  config,
  lib,
  pkgs,
  ...
}:
let
  sourceDir = ../../../../configs/yazi/.config/yazi;
  sourceConfig = builtins.fromTOML (builtins.readFile (sourceDir + /yazi.toml));
  laptopConfig = sourceConfig // {
    opener = builtins.removeAttrs sourceConfig.opener [ "portproton" ];
    open = sourceConfig.open // {
      rules = builtins.filter (rule: (rule.name or "") != "*.exe") sourceConfig.open.rules;
    };
  };
in
{
  options.dotfiles.yazi.portproton = lib.mkEnableOption "opening Windows executables with PortProton";
  config = {
    xdg.configFile."yazi/yazi.toml".source =
      if config.dotfiles.yazi.portproton then
        sourceDir + /yazi.toml
      else
        (pkgs.formats.toml { }).generate "yazi.toml" laptopConfig;
    dotfiles.protectedFiles = lib.optional config.dotfiles.protectStowFiles ".config/yazi/yazi.toml";
  };
}
