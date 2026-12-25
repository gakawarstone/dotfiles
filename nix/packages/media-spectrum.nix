{
  buildBloodPackage,
  lib,
}:

buildBloodPackage {
  pname = "media-spectrum";
  version = "0.1.0";
  src = ../../packages/media-spectrum;
  doLint = true;

  meta = {
    description = "Frequency levels of the audio output for the Quickshell bar";
    mainProgram = "media-spectrum";
    platforms = lib.platforms.linux;
  };
}
