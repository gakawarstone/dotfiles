# Each service and timer on both machines must report its failure. Services that
# retry while the machine is offline must not report the first attempt.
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
  early =
    home:
    lib.filter (name: home.systemd.user.services.${name}.Service.RestartMode or "normal" != "direct") [
      "dotfiles-outdated"
      "worktree-cleanup"
    ];
  onBoth = f: f homes."gws@arch".config ++ f hosts.gklaptop.config.home-manager.users.gws;
  units = onBoth wrong;
  earlyUnits = onBoth early;
in
assert lib.assertMsg (units == [ ]) "Wrong OnFailure in: ${toString units}";
assert lib.assertMsg (earlyUnits == [ ]) "RestartMode is not direct in: ${toString earlyUnits}";
pkgs.runCommand "problem-notification" { } ''touch "$out"''
