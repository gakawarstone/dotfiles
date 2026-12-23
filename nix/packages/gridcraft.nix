{
  fetchurl,
  lib,
  rustPlatform,
  makeWrapper,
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
  pname = "gridcraft";
  version = "0.20.0";

  src = fetchurl {
    name = "gridcraft-${version}.tar.gz";
    url = "https://codeload.github.com/storytold/gridcraft/tar.gz/refs/tags/v${version}";
    hash = "sha256-XBxXmXFsO9DOf0liMp56dQoYEPwvYNDuZilgID2bKxo=";
  };

  # Nix skips the unused patches listed in Cargo.lock when vendoring.
  postPatch = ''
    sed -Ei '/^egui_(demo_lib|inspection|system_font_provider) = /d' Cargo.toml
  '';
  cargoHash = "sha256-MY7wXgsN56KZfD17jvzUGlhUirce83R1KZp/VmsyOoo=";
  nativeBuildInputs = [ makeWrapper ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";
  cargoBuildFlags = [
    "-p"
    "gridcraft"
    "-p"
    "gridcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "gridcraft-xlsx"
    "--lib"
  ];

  postInstall = ''
    install -Dm644 packaging/linux/*.desktop -t "$out/share/applications"
    install -Dm644 packaging/linux/*.mime.xml "$out/share/mime/packages/ai.storyteller.gridcraft.xml"
    mkdir -p "$out/share/icons"
    cp -r assets/app-icon/hicolor "$out/share/icons/"
    wrapProgram "$out/bin/gridcraft" --prefix LD_LIBRARY_PATH : ${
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
    description = "GridCraft spreadsheet editor for Excel workbooks";
    homepage = "https://github.com/storytold/gridcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "gridcraft";
  };
}
