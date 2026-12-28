# Each service and timer on both machines must report its failure.
{
  pkgs,
  hosts,
  homes,
}:
let
  inherit (pkgs) lib;
  unitsOf =
    home:
    lib.filterAttrs (
      name: _: builtins.match "systemd/user/[^/]+\\.(service|timer)" name != null
    ) home.xdg.configFile;
  check = home: ''
    ${lib.concatStrings (
      lib.mapAttrsToList (name: file: ''
        expect ${lib.escapeShellArg (baseNameOf name)} ${file.source}
      '') (unitsOf home)
    )}
  '';
in
pkgs.runCommand "problem-notification" { } ''
  expect() {
    if [[ $1 == dotfiles-failure@.service ]]; then
      ! grep '^OnFailure=' "$2"
    else
      grep -qxF 'OnFailure=dotfiles-failure@%n.service' "$2" || { echo "$1 has no OnFailure"; exit 1; }
    fi
  }
  ${check homes."gws@arch".config}
  ${check hosts.gklaptop.config.home-manager.users.gws}
  touch "$out"
''
