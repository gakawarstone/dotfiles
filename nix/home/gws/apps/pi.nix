{ lib, pkgs, ... }:
let
  files = {
    ".pi/agent/extensions/pi-greeting.ts".source = ../../../../configs/pi/pi-greeting.ts;
    ".pi/agent/extensions/firecrawl.ts".source = pkgs.replaceVars ../../../../configs/pi/firecrawl.ts {
      fcb = lib.getExe pkgs.firecrawl-blood;
    };
    ".pi/agent/themes/catppuccin-mocha.json".source =
      ../../../../configs/pi/themes/catppuccin-mocha.json;
  };
in
{
  home.packages = [ pkgs.firecrawl-blood ];
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;
}
