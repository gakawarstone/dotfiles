# Lets the Soloist player that Spotifast downloads run through nix-ld on NixOS.
{
  makeWrapper,
  spotifast,
  stdenv,
  symlinkJoin,
}:

symlinkJoin {
  inherit (spotifast) name version meta;
  paths = [ spotifast ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    # Soloist loads libpulse from Spotifast's nixpkgs, which can need a newer glibc
    # than the system's, so give it the loader from the same nixpkgs.
    wrapProgram "$out/bin/spotifast" \
      --set NIX_LD ${stdenv.cc.bintools.dynamicLinker} \
      --set NIX_LD_LIBRARY_PATH ${stdenv.cc.cc.lib}/lib
  '';
}
