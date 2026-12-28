# Programming languages for both machines. The major versions are pinned here and
# change only on purpose. See nix/docs/languages.md.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dotfiles.languages;
  jdks = {
    "25" = pkgs.jdk25;
    "24" = pkgs.jdk24;
    "21" = pkgs.jdk21;
  };
in
{
  options.dotfiles.languages.unversionedPython = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Whether `python` and `python3` come from Nix, not only `python3.x`.";
  };

  config = {
    programs.java = {
      enable = true;
      package = pkgs.jdk25;
    };

    # Stable paths for IDE SDKs and Gradle's local toolchain discovery.
    home.file = lib.mapAttrs' (
      version: jdk: lib.nameValuePair ".jdks/java-${version}" { source = "${jdk.home}"; }
    ) jdks;
    home.sessionVariables = lib.mapAttrs' (
      version: jdk: lib.nameValuePair "JAVA_${version}_HOME" "${jdk.home}"
    ) jdks;

    home.packages = [
      pkgs.nodejs_26
      pkgs.go_1_27
      pkgs.dotnet-sdk_11
      (pkgs.python-for-wheels.override {
        python = pkgs.python314;
        unversioned = cfg.unversionedPython;
      })
      # Some projects do not support 3.14 yet.
      (lib.lowPrio (
        pkgs.python-for-wheels.override {
          python = pkgs.python313;
          unversioned = false;
        }
      ))
    ]
    # Newer than in the stable release.
    ++ (with pkgs.unstableLanguages; [
      bun
      cargo
      clippy
      rustc
      rustfmt
    ]);
  };
}
