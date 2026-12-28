{
  buildBloodPackage,
  fetchurl,
  lib,
  libnotify,
  makeWrapper,
  stdenv,
  tinyasr,
  transcribe-cpp,
  wtype,
}:
let
  # Detects the language itself, among them Russian, German and English.
  parakeet = fetchurl {
    url = "https://huggingface.co/handy-computer/parakeet-ultra-gguf/resolve/39eeb55181f0d354fd934f06e92fd8d5037fed8e/parakeet-ultra-Q8_0.gguf";
    hash = "sha256-AHpZdh6SWHefGJ3zlrUNErg7tbeeZt9LlVwjDS8qClk=";
  };
in

buildBloodPackage {
  pname = "dictate";
  version = "0.1.0";
  src = ../../packages/dictate;
  doLint = true;

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [
    # The Rust library unwinds with libgcc_s.
    stdenv.cc.cc.lib
    tinyasr
    transcribe-cpp
  ];

  # parec comes from the system, as for media-spectrum. The tests replace all three.
  postInstall = ''
    wrapProgram "$out/bin/dictate" \
      --set DICTATE_PARAKEET ${parakeet} \
      --set DICTATE_TINYASR ${tinyasr}/share/tinyasr \
      --suffix PATH : ${
        lib.makeBinPath [
          libnotify
          wtype
        ]
      }
  '';

  meta = {
    description = "Types speech into the focused window, transcribed offline";
    mainProgram = "dictate";
    platforms = [ "x86_64-linux" ];
  };
}
