{
  buildBloodPackage,
  lib,
  libnotify,
  makeWrapper,
  stdenv,
  tinyasr,
  wtype,
}:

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
  ];

  # parec comes from the system, as for media-spectrum. The tests replace all three.
  postInstall = ''
    wrapProgram "$out/bin/dictate" \
      --set DICTATE_MODELS ${tinyasr}/share/tinyasr \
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
