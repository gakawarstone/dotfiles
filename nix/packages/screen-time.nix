{
  buildBloodPackage,
  lib,
}:

buildBloodPackage {
  pname = "screen-time";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ../../packages/screen-time;
    fileset = lib.fileset.fileFilter (file: file.hasExt "blood") ../../packages/screen-time;
  };
  doLint = true;

  meta = {
    description = "ActivityWatch summary for the Quickshell screen-time window";
    mainProgram = "screen-time";
    platforms = lib.platforms.linux;
  };
}
