{
  config,
  lib,
  pkgs,
  ...
}:
{
  home.packages = [ pkgs.autoUpdating.zen-browser ];

  # This manages the policy data. scripts/install_zen_policy.sh links it from /etc.
  xdg.dataFile."zen-dotfiles/policies.json".source = ../../../../configs/zen/policies.json;
  dotfiles.protectedFiles = [ ".local/share/zen-dotfiles/policies.json" ];

  # The browser chooses the profile at runtime. Let linkGeneration clean up
  # links from the old, fixed-profile module before linking the active profile.
  home.activation.linkZenProfile = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if ! run env PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gawk
      ]
    } \
      ${pkgs.bash}/bin/bash ${../../../../configs/zen/install.sh} \
      --home-manager ${lib.escapeShellArg config.home.homeDirectory}; then
      warnEcho "Skipping Zen setup. Home Manager will continue with the other settings."
    fi
  '';
}
