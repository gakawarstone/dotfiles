{ lib, pkgs, ... }:
let
  files = {
    # ~/.local/bin comes before the Nix profile in PATH. Claude Code also writes this
    # path into its launcher for claude-cli:// links, and otherwise a store path.
    ".local/bin/claude".source = lib.getExe pkgs.autoUpdating.claude-code;
  };
in
{
  home.file = files;
  dotfiles.protectedFiles = builtins.attrNames files;
}
