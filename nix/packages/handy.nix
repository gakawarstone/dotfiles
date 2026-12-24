# Handy with Catppuccin Mocha as its dark theme. The colors are compiled in.
{ handy }:
handy.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./handy-mocha.patch ];
  env = old.env // {
    CARGO_PROFILE_RELEASE_LTO = "false";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
  };
  # nixpkgs already tests this version, and the patch only changes styles.
  doCheck = false;
  # The install phase relies on the check phase entering this directory.
  preInstall = "cd src-tauri";
})
