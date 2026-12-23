{
  alsa-lib,
  autoPatchelfHook,
  dbus,
  fetchurl,
  lib,
  libGL,
  libpulseaudio,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  makeWrapper,
  pipewire,
  stdenv,
  wayland,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "spotifast";
  version = "0.18.0";

  # The release build runs on stable nixpkgs, so the Soloist player it downloads
  # shares a glibc with the libraries below when nix-ld starts it on NixOS.
  src = fetchurl {
    url = "https://github.com/crmne/spotifast/releases/download/v${finalAttrs.version}/spotifast-v${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-5cMPEJWXjAYW91mg7WC5wmoYR4jw1Ln3Xfo32OcpUQA=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    alsa-lib
    pipewire
    stdenv.cc.cc.lib
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 spotifast "$out/bin/spotifast"
    install -Dm644 packaging/applications/spotifast.desktop -t "$out/share/applications"
    install -Dm644 packaging/icons/spotifast.svg -t "$out/share/icons/hicolor/scalable/apps"
    runHook postInstall
  '';

  # Spotifast and Soloist load these at run time. Without a client.conf Soloist
  # skips PipeWire, and the equalizer and visualizers get no audio.
  postFixup = ''
    wrapProgram "$out/bin/spotifast" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          dbus
          libGL
          libpulseaudio
          libx11
          libxcursor
          libxi
          libxkbcommon
          libxrandr
          pipewire
          wayland
        ]
      } \
      --set-default PIPEWIRE_CONFIG_DIR ${pipewire}/share/pipewire
  '';

  meta = {
    description = "Fast native Spotify client with local playback and Spotify Connect";
    homepage = "https://spotifast.rocks";
    license = lib.licenses.mit;
    mainProgram = "spotifast";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
