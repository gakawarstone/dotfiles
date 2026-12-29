{
  appimageTools,
  fetchurl,
  lib,
}:

let
  pname = "helium";
  version = "0.23.4.1";

  src = fetchurl {
    url = "https://github.com/imputnet/helium-linux/releases/download/${version}/helium-${version}-x86_64.AppImage";
    hash = "sha256-6ZR36v3U5pecXNxpZRzKapBGi9h7g8PgeKO6KVoDaZs=";
  };

  contents = appimageTools.extractType2 {
    inherit pname version src;
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # Helium loads libva at run time to decode video on the GPU.
  extraPkgs = pkgs: [ pkgs.libva ];

  # The FHS environment hides host fonts referenced by /etc/fonts on Arch.
  extraBuildCommands = "mkdir -p $out/usr/share/fonts";
  extraBwrapArgs = [
    "--ro-bind-try /usr/share/fonts /usr/share/fonts"
    "--ro-bind-try /usr/share/fontconfig /usr/share/fontconfig"
  ];

  extraInstallCommands = ''
    install -Dm444 "${contents}/helium.desktop" \
      "$out/share/applications/helium.desktop"
    install -Dm444 "${contents}/helium.png" \
      "$out/share/icons/hicolor/512x512/apps/helium.png"
  '';

  meta = {
    description = "Private, fast, and user-friendly Chromium browser";
    homepage = "https://helium.computer/";
    license = lib.licenses.gpl3Only;
    mainProgram = "helium";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
