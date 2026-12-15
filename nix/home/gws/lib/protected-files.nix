{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.dotfiles = {
    # Arch still has files from Stow. The laptop uses HM's normal backups.
    protectStowFiles = lib.mkEnableOption "extra checks for an existing Stow installation";
    protectedFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Home-relative paths that must be free or owned by Home Manager.";
    };
  };

  config.home.activation.checkProtectedFiles = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-files.sh} ${
      lib.escapeShellArgs ([ config.home.homeDirectory ] ++ config.dotfiles.protectedFiles)
    }
  '';
}
