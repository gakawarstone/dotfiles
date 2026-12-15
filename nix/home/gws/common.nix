{
  imports = [
    ./lib/protected-files.nix
    ./apps/configs.nix
    ./apps/opencode.nix
    ./apps/yazi.nix
    ./shared-skills.nix
    ./codex.nix
    ./desktop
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
