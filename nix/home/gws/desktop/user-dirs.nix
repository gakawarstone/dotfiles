{ config, ... }:
let
  home = config.home.homeDirectory;
in
{
  # Applications read these from ~/.config/user-dirs.dirs, or ask `xdg-user-dir`.
  # On Arch, use HOME_MANAGER_BACKUP_EXT=user-dirs-backup for the first switch with
  # an unmanaged file.
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    download = "${home}/Downloads";
    documents = "${home}/Documents";
    music = "${home}/Music";
    pictures = "${home}/Images";
    videos = "${home}/Videos";
    projects = "${home}/Projects";
    # The home directory itself means that a directory is disabled. Without an
    # entry, applications would use ~/Desktop.
    desktop = home;
    publicShare = home;
    templates = home;
  };
}
