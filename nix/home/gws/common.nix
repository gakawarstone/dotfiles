{
  imports = [
    ./shared-skills.nix
    ./codex.nix
    ./gtk.nix
    ./helium-userstyles.nix
    ./herdr.nix
    ./stay.nix
    ./ideavim.nix
    ./web-apps.nix
  ];

  xdg.dataFile."applications/telegram-catppuccin.desktop".source =
    ../../../configs/xdg/.local/share/applications/telegram-catppuccin.desktop;
}
