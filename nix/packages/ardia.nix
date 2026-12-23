{
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  autoPatchelfHook,
  bash,
  cairo,
  coreutils,
  cups,
  dbus,
  expat,
  fetchurl,
  glib,
  gnugrep,
  gtk3,
  lib,
  libGL,
  libdrm,
  libgbm,
  libnotify,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  makeWrapper,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  speechd-minimal,
  stdenv,
  systemdLibs,
  util-linux,
  vulkan-loader,
  wayland,
  wrapGAppsHook3,
  xdg-utils,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ardia";
  version = "0.2.52";

  src = fetchurl {
    url = "https://github.com/ardia-browser/ardia/releases/download/v${finalAttrs.version}/Ardia-${finalAttrs.version}-linux-x64.tar.xz";
    hash = "sha256-4M1yNt8sD7l8dYoaj7iMvvC+ZBjNgBy5sTSSNGqbRBQ=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libGL
    libdrm
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    systemdLibs
  ];

  # Opened at run time, both by Chromium and by the interface in libardia_app.so.
  appendRunpaths = [
    (lib.makeLibraryPath [
      libGL
      libnotify
      libpulseaudio
      libsecret
      libva
      libxcursor
      libxkbcommon
      pciutils
      pipewire
      speechd-minimal
      systemdLibs
      vulkan-loader
      wayland
    ])
  ];

  # Optional Qt theming shims.
  autoPatchelfIgnoreMissingDeps = [
    "libQt5Core.so.5"
    "libQt5Gui.so.5"
    "libQt5Widgets.so.5"
    "libQt6Core.so.6"
    "libQt6Gui.so.6"
    "libQt6Widgets.so.6"
  ];

  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib" "$out/share"
    cp -a lib/ardia "$out/lib/ardia"
    cp -a share/applications share/icons "$out/share"
    # The store cannot hold a setuid helper; the sandbox uses user namespaces.
    rm "$out/lib/ardia/chrome-sandbox"
    # Unlike the bundled loader, this one also finds drivers on NixOS.
    ln -sf ${lib.getLib vulkan-loader}/lib/libvulkan.so.1 "$out/lib/ardia/libvulkan.so.1"
    # NVIDIA's Vulkan driver needs libEGL, which the interface does not load itself.
    patchelf --add-needed libEGL.so.1 "$out/lib/ardia/libardia_app.so"
    runHook postInstall
  '';

  # The updater's verifier is static, and patching it makes it crash.
  dontAutoPatchelf = true;
  postFixup = ''
    mv "$out/lib/ardia/ardia-update-verify" "$TMPDIR"
    autoPatchelf "$out"
    mv "$TMPDIR/ardia-update-verify" "$out/lib/ardia"
  '';

  # APPIMAGE names whichever AppImage started the calling terminal. Ardia's
  # updater would treat that file as its own.
  preFixup = ''
    makeWrapper "$out/lib/ardia/ardia-launch" "$out/bin/ardia" \
      "''${gappsWrapperArgs[@]}" \
      --unset APPIMAGE \
      --unset APPDIR \
      --prefix PATH : ${
        lib.makeBinPath [
          bash
          coreutils
          gnugrep
          util-linux
        ]
      } \
      --suffix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  meta = {
    description = "Chromium browser with a sidebar and a CLI for agents";
    homepage = "https://ardia.dev";
    license = lib.licenses.gpl3Only;
    mainProgram = "ardia";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
