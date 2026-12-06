{
  config,
  lib,
  pkgs,
  ...
}:
let
  source = "${config.home.homeDirectory}/dotfiles/configs/herdr/.config/herdr/config.toml";
  seedEndpoints = pkgs.writeShellApplication {
    name = "seed-herdr-endpoints";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      directory=$1
      target="$directory/endpoints.json"
      if [[ -e "$target" || -L "$target" ]]; then
        exit 0
      fi

      umask 077
      mkdir -p -- "$directory"
      staged=$(mktemp -- "$directory/.endpoints.XXXXXX")
      trap 'rm -f -- "$staged"' EXIT
      cat ${../../../configs/herdr/.local/state/herdr/client/endpoints.json} > "$staged"
      mv -T --update=none -- "$staged" "$target"
    '';
  };
in
{
  # Herdr can edit its config; keep the existing checkout as the writable source.
  xdg.configFile."herdr/config.toml".source = config.lib.file.mkOutOfStoreSymlink source;
  home.activation.checkHerdrOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-herdr-target.sh} ${lib.escapeShellArg "${config.xdg.configHome}/herdr"} ${lib.escapeShellArg source}
  '';

  # Herdr updates the endpoint catalog itself and refuses symlinked state files.
  home.activation.seedHerdrEndpoints = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    herdrStateHome=${lib.escapeShellArg config.xdg.stateHome}
    run ${lib.getExe seedEndpoints} "''${XDG_STATE_HOME:-$herdrStateHome}/herdr/client"
  '';
}
