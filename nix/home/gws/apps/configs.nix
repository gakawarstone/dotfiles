{ config, lib, ... }:
let
  sources = ../../../../configs;
  fish = sources + /fish/.config/fish;
  herdr = sources + /herdr-app/.config/herdr-app;
  # Herdr keeps its state and its own layouts and mods in the same directory,
  # so link only our entries.
  herdrFiles = lib.genAttrs' [
    "layouts/minimal.json"
    "mods/minimal-new-menu"
    "mods/minimal-side"
    "mods/minimal-tabs"
    "themes/catppuccin-mocha.json"
  ] (path: lib.nameValuePair "herdr-app/${path}" { source = herdr + "/${path}"; });
  files = herdrFiles // {
    "bat/config".source = sources + /bat/.config/bat/config;
    "lazygit/config.yml".source = sources + /lazygit/.config/lazygit/config.yml;
    "starship.toml".source = sources + /starship/.config/starship.toml;
    "zathura/zathurarc".source = sources + /zathura/.config/zathura/zathurarc;
  };
  schemes = sources + /okular/.local/share/color-schemes;
  colors = {
    "color-schemes/CatppuccinLatteMauve.colors".source = schemes + /CatppuccinLatteMauve.colors;
    "color-schemes/CatppuccinMochaMauve.colors".source = schemes + /CatppuccinMochaMauve.colors;
  };
in
{
  xdg.configFile = files // {
    fish = {
      source = fish;
      recursive = true;
    };
  };
  xdg.dataFile = colors;
  dotfiles.protectedFiles = lib.optionals config.dotfiles.protectStowFiles (
    map (name: ".config/${name}") (builtins.attrNames files)
    ++ map (name: ".local/share/${name}") (builtins.attrNames colors)
    ++ map (file: ".config/fish/${lib.removePrefix "${toString fish}/" (toString file)}") (
      lib.filesystem.listFilesRecursive fish
    )
  );
}
