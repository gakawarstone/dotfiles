{
  fetchFromGitHub,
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

let
  # Keep the revision in sync with harfbuzz-subset-sys in Cargo.lock.
  harfbuzz = fetchFromGitHub {
    owner = "storytold";
    repo = "harfbuzz";
    rev = "f32ed1e548eaa8852bff47e49a90629a013a2faa";
    hash = "sha256-PlEbAy24wV10hgRVj5hNVA+x9f6nR6ltWKOPC2LTDZw=";
  };
in
rustPlatform.buildRustPackage rec {
  pname = "wordcraft";
  version = "0.21.0";

  src = fetchurl {
    name = "wordcraft-${version}.tar.gz";
    url = "https://codeload.github.com/storytold/wordcraft/tar.gz/refs/tags/v${version}";
    hash = "sha256-bXoDW5zulDZsuV/yiyLec8HNUzBLv6aj1l2pP403jsg=";
  };

  # Nix skips the unused patches listed in Cargo.lock when vendoring.
  postPatch = ''
    sed -Ei '/^(egui_(demo_lib|inspection|system_font_provider)|hayro) = /d' Cargo.toml
    # harfbuzz-subset-sys compiles ../../src, which vendoring leaves out.
    grep -q 'harfbuzz.git?rev=${harfbuzz.rev}#' Cargo.lock
    ln -s ${harfbuzz}/src "$cargoDepsCopy/src"
  '';
  cargoHash = "sha256-a58tG5ymz3kNeEwjGXchuc43pWskIN+MD/ToOCoy9Rw=";
  nativeBuildInputs = [ makeWrapper ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";
  cargoBuildFlags = [
    "-p"
    "wordcraft"
    "-p"
    "wordcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "wordcraft-docx"
    "--lib"
  ];

  postInstall = ''
    install -Dm644 packaging/linux/*.desktop -t "$out/share/applications"
    install -Dm644 packaging/linux/*.mime.xml "$out/share/mime/packages/ai.storyteller.wordcraft.xml"
    mkdir -p "$out/share/icons"
    cp -r assets/app-icon/hicolor "$out/share/icons/"
    wrapProgram "$out/bin/wordcraft" --prefix LD_LIBRARY_PATH : ${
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
    description = "WordCraft word processor for Word documents";
    homepage = "https://github.com/storytold/wordcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "wordcraft";
  };
}
