let
  files = {
    ".pi/agent/themes/catppuccin-mocha.json".source =
      ../../../../configs/pi/themes/catppuccin-mocha.json;
  };
in
{
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;
  dotfiles.mergedSettings.".pi/agent/settings.json" = ../../../../configs/pi/shared-settings.json;
}
