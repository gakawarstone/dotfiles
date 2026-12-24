{
  autoPatchelfHook,
  fetchurl,
  lib,
  libGL,
  libx11,
  libxcb,
  libxkbcommon,
  makeDesktopItem,
  makeWrapper,
  stdenv,
  vulkan-loader,
  wayland,
}:

let
  desktopItem = makeDesktopItem {
    name = "herdr-app";
    exec = "herdr-app";
    desktopName = "Herdr";
    comment = "Terminals and coding agents that keep running";
    icon = "herdr-app";
    categories = [ "Development" ];
    startupWMClass = "herdr-app";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "herdr-app";
  version = "0.1.21";

  src = fetchurl {
    url = "https://releases.herdr.dev/app/${finalAttrs.version}/herdr-app-linux-x86_64.tar.gz";
    hash = "sha256-vNUFWyMJJozdnn+ktt36Pjq8XG/7Ez3L5hzqRKSlHTU=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    libGL
    libx11
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];
  # Opened at run time. LD_LIBRARY_PATH would also reach the programs in its terminals.
  runtimeDependencies = [
    libGL
    libxkbcommon
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-app "$out/bin/herdr-app"
    # NVIDIA's Vulkan driver needs these, and Herdr does not load them itself.
    patchelf --add-needed libX11.so.6 --add-needed libEGL.so.1 "$out/bin/herdr-app"
    install -Dm644 herdr-app.svg -t "$out/share/icons/hicolor/scalable/apps"
    install -Dm644 LICENSE THIRD-PARTY-NOTICES -t "$out/share/licenses/herdr-app"
    install -Dm644 ${desktopItem}/share/applications/herdr-app.desktop -t "$out/share/applications"
    wrapProgram "$out/bin/herdr-app" --set HERDR_APP_NO_UPDATE 1
    runHook postInstall
  '';

  meta = {
    description = "Desktop app for terminals and coding agents";
    homepage = "https://herdr.dev";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
