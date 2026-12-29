# Each service and timer on both machines must report its failure.
{
  pkgs,
  hosts,
  homes,
}:
let
  inherit (pkgs) lib;
  handler = "dotfiles-failure@";
  # Reads only the settings. The unit files would pull in every program they
  # start, for example llama.cpp with CUDA.
  wrong =
    home:
    let
      inherit (home.systemd.user) services timers;
      silent = lib.filterAttrs (
        _: unit: !lib.elem "${handler}%n.service" (lib.toList (unit.Unit.OnFailure or [ ]))
      );
    in
    lib.attrNames (silent (removeAttrs services [ handler ]))
    ++ lib.attrNames (silent timers)
    ++ lib.optional (services.${handler}.Unit ? OnFailure) handler;
  units = wrong homes."gws@arch".config ++ wrong hosts.gklaptop.config.home-manager.users.gws;
in
assert lib.assertMsg (units == [ ]) "Wrong OnFailure in: ${toString units}";
pkgs.runCommand "problem-notification" { } ''touch "$out"''
