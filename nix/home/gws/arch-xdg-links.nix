let
  source = ../../../configs/xdg;
in
{
  home.file = {
    ".local/share/applications/foot-directory.desktop".source =
      source + /.local/share/applications/foot-directory.desktop;
  };
  dotfiles.protectedFiles = [
    ".local/share/applications/foot-directory.desktop"
  ];
}
