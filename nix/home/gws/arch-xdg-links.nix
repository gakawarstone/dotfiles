let
  source = ../../../configs/xdg;
in
{
  home.file = {
    ".local/share/applications/foot-directory.desktop".source =
      source + /.local/share/applications/foot-directory.desktop;
  };
  xdg.configFile."mimeapps.list".source = ../../../configs/xdg-arch/.config/mimeapps.list;
  dotfiles.protectedFiles = [
    ".local/share/applications/foot-directory.desktop"
    ".config/mimeapps.list"
  ];
}
