{
  config,
  lib,
  pkgs,
  ...
}:
let
  source = "${config.home.homeDirectory}/dotfiles/configs/herdr/.config/herdr/config.toml";
  target = "${config.xdg.configHome}/herdr";
  relativeTarget = lib.removePrefix "${config.home.homeDirectory}/" target;
  prepareTarget = mode: ''
    herdrLegacyLink=""
    if [[ -v oldGenPath ]]; then
      herdrLegacyLink="$(realpath -e "$oldGenPath/home-files")"/${lib.escapeShellArg relativeTarget}
    fi
    ${lib.optionalString (mode == "migrate") "run "}${pkgs.bash}/bin/bash ${./prepare-herdr-target.sh} \
      ${lib.escapeShellArg target} ${lib.escapeShellArg source} ${mode} "$herdrLegacyLink"
  '';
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
  home.activation.checkHerdrOwnership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] (
    prepareTarget "check"
  );
  home.activation.migrateHerdrDirectory =
    lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ]
      (prepareTarget "migrate");

  # Herdr updates the endpoint catalog itself and refuses symlinked state files.
  home.activation.seedHerdrEndpoints = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    herdrStateHome=${lib.escapeShellArg config.xdg.stateHome}
    run ${lib.getExe seedEndpoints} "''${XDG_STATE_HOME:-$herdrStateHome}/herdr/client"
  '';
}
