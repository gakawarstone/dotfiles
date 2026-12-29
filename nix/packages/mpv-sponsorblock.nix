{
  fetchFromGitHub,
  lib,
  mpv-unwrapped,
  rustPlatform,
}:

rustPlatform.buildRustPackage {
  pname = "mpv-sponsorblock";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "TheCactusVert";
    repo = "mpv-sponsorblock";
    rev = "981531b496e137a34f5dad9b81a7ba2f5b212f5c";
    hash = "sha256-vuBcF7/obaQRlIzd3nhc2g2/WmzYl2vzG3tqnzA0mJI=";
  };
  cargoHash = "sha256-ApqSp6zNdIs4dYBX0gm+kjLEpME3Kl2jeVDxJ8i3DZA=";

  nativeBuildInputs = [ rustPlatform.bindgenHook ];
  buildInputs = [ mpv-unwrapped ];

  meta = {
    description = "Rust plugin for mpv that skips sponsored segments";
    homepage = "https://github.com/TheCactusVert/mpv-sponsorblock";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
