{
  fetchurl,
  lib,
  rustPlatform,
  makeWrapper,
  pkg-config,
  alsa-lib,
  libGL,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
}:

rustPlatform.buildRustPackage rec {
  pname = "deckcraft";
  version = "0.20.0";

  src = fetchurl {
    name = "deckcraft-${version}.tar.gz";
    url = "https://codeload.github.com/storytold/deckcraft/tar.gz/refs/tags/v${version}";
    hash = "sha256-Puyl5xw+510FCk5vkBeSG8tZ4aZDx3XqvH4zs7VPJDY=";
  };

  # Nix skips the unused patches listed in Cargo.lock when vendoring.
  postPatch = ''
    sed -Ei '/^egui_(demo_lib|inspection|system_font_provider) = /d' Cargo.toml
  '';
  cargoHash = "sha256-JpncnX153QBLRVOLgAA0dhv20Xtju5SVFFCi1pxdBRw=";
  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [ alsa-lib ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";
  cargoBuildFlags = [
    "-p"
    "deckcraft"
    "-p"
    "deckcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "deckcraft-pptx"
    "--lib"
  ];

  postInstall = ''
    install -Dm644 packaging/linux/*.desktop -t "$out/share/applications"
    install -Dm644 packaging/linux/*.mime.xml "$out/share/mime/packages/ai.storyteller.deckcraft.xml"
    mkdir -p "$out/share/icons"
    cp -r assets/app-icon/hicolor "$out/share/icons/"
    wrapProgram "$out/bin/deckcraft" --prefix LD_LIBRARY_PATH : ${
      lib.makeLibraryPath [
        libGL
        libxkbcommon
        wayland
        vulkan-loader
        libx11
        libxcb
        libxcursor
        libxi
        libxrandr
      ]
    }
  '';

  meta = {
    description = "DeckCraft presentation editor for PowerPoint files";
    homepage = "https://github.com/storytold/deckcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "deckcraft";
  };
}
