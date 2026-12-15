{
  config,
  lib,
  pkgs,
  ...
}:
{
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
