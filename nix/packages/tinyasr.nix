# Telegram's offline speech recognition as a C library, with its models for
# Russian, English and Ukrainian.
{
  cargo,
  fetchFromGitHub,
  fetchurl,
  lib,
  rustc,
  stdenv,
}:
let
  rev = "39021c5372df3d311c9968583c60331e03ab097b";
  # Kept out of the source, whose repository holds the models of all languages.
  model =
    name: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/dkaraush/tinyasr/${rev}/models/${name}.gz";
      inherit hash;
    };
  models = {
    "en-ru-uk.tzf" = model "en-ru-uk.tzf" "sha256-UhXU5skLnBGfEmeGLYODO6W26pwoxd9Ovv5CZeJvL1M=";
    # Tells Russian from English, since a recognition takes one language.
    "tinylid.bin" = model "tinylid.bin" "sha256-PFqE6O8hyCRfB6n+Hz6iwL8TZrKi237MJmaNSR7Pjnk=";
    "silero_vad.onnx" = model "silero_vad.onnx" "sha256-T0/QlPfQWoUtA3xcGQyR/SwLhwR/T3iNpjrXMi5/vBM=";
  };
in
stdenv.mkDerivation {
  pname = "tinyasr";
  version = "0.1.0-unstable-2026-12-23";

  src = fetchFromGitHub {
    owner = "dkaraush";
    repo = "tinyasr";
    inherit rev;
    sparseCheckout = [
      "include"
      "src"
    ];
    hash = "sha256-xqrJier34bpUCI5ifA50uxItzYKR1Su/H10eKitqNao=";
  };

  nativeBuildInputs = [
    cargo
    rustc
  ];

  # The crate has no dependencies, so Cargo needs neither a lock file nor a network.
  buildPhase = ''
    runHook preBuild
    CARGO_HOME=$TMPDIR/cargo cargo build --release --offline --features c-api
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 target/release/libtinyasr.a -t "$out/lib"
    install -Dm644 include/*.h -t "$out/include"
    mkdir -p "$out/share/tinyasr"
    ${lib.concatLines (
      lib.mapAttrsToList (name: file: ''gunzip -c ${file} > "$out/share/tinyasr/${name}"'') models
    )}
    runHook postInstall
  '';

  meta = {
    description = "On-device multilingual speech recognition";
    homepage = "https://github.com/dkaraush/tinyasr";
    license = lib.licenses.gpl3Plus;
    platforms = [ "x86_64-linux" ];
  };
}
