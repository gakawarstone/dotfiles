{
  config,
  lib,
  pkgs,
  ...
}:
let
  python = pkgs.python3.withPackages (packages: [ packages.tomlkit ]);
in
{
  options.dotfiles.mergedSettings = lib.mkOption {
    type = lib.types.attrsOf lib.types.path;
    default = { };
    description = ''
      Home-relative JSON or TOML files that applications rewrite, mapped to the
      settings to merge into them. Keys missing from the settings stay untouched.
    '';
  };

  # A read-only link would stop the applications from saving their own state.
  config.home.activation.mergeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    lib.concatStrings (
      lib.mapAttrsToList (target: source: ''
        run ${python}/bin/python3 -B ${./merge-settings.py} ${source} \
          ${lib.escapeShellArg "${config.home.homeDirectory}/${target}"} \
          || warnEcho ${lib.escapeShellArg "Shared settings were not applied to ~/${target}"}
      '') config.dotfiles.mergedSettings
    )
  );
}
