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
  libxcursor,
  libxi,
  libxrandr,
}:

rustPlatform.buildRustPackage rec {
  pname = "mailcraft";
  version = "0.18.0";

  src = fetchurl {
    name = "mailcraft-${version}.tar.gz";
    url = "https://codeload.github.com/UCSLabs/mailcraft/tar.gz/refs/tags/v${version}";
    hash = "sha256-Hj4gm80gyO9a/CpXuFZTPjgNoc3JVf+wVLefi57Txzo=";
  };

  patches = [ ./mailcraft-mocha.patch ];
  cargoHash = "sha256-pMTFoJQPxoxtx9u3iSUaHPDr93wr8OtAl7T2CqQsqBg=";
  nativeBuildInputs = [ makeWrapper ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";
  env.CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
  cargoBuildFlags = [
    "-p"
    "mailcraft"
    "-p"
    "mailcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "mailcraft-ui-egui"
    "--lib"
    "theme::"
  ];

  postInstall = ''
    install -Dm644 packaging/linux/*.desktop -t "$out/share/applications"
    install -Dm644 packaging/linux/*.mime.xml "$out/share/mime/packages/io.github.billsecond.mailcraft.xml"
    mkdir -p "$out/share/icons"
    cp -r assets/app-icon/hicolor "$out/share/icons/"
    wrapProgram "$out/bin/mailcraft" --prefix LD_LIBRARY_PATH : ${
      lib.makeLibraryPath [
        libGL
        libxkbcommon
        wayland
        vulkan-loader
        libx11
        libxcursor
        libxi
        libxrandr
      ]
    }
  '';

  meta = {
    description = "MailCraft email client with Catppuccin Mocha dark mode";
    homepage = "https://github.com/UCSLabs/mailcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "mailcraft";
  };
}
