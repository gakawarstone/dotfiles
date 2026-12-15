{ config, ... }:
let
  source = config.lib.file.mkOutOfStoreSymlink "${config.xdg.stateHome}/dotfiles-theme/current/gtk.css";
  files = {
    "gtk-3.0/gtk.css".source = source;
    "gtk-4.0/gtk.css".source = source;
    "gtk-4.0/gtk-dark.css".source = source;
  };
in
{
  xdg.configFile = files;
  dotfiles.protectedFiles = map (name: ".config/${name}") (builtins.attrNames files);
}
