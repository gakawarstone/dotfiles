{
  alsa-lib,
  appimageTools,
  at-spi2-atk,
  autoPatchelfHook,
  cairo,
  cups,
  dbus,
  desktop-file-utils,
  expat,
  fetchurl,
  gdk-pixbuf,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  lib,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  makeDesktopItem,
  makeWrapper,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  stdenv,
  systemdLibs,
  vulkan-loader,
  xdg-utils,
  version ? "0.1.19-nightly.20261228.6924",
  hash ? "sha256-jfBAj9X3Bpqtonu+u8MTN2CgwpmlniVoLyvGez/NIN8=",
}:

let
  pname = "t3code";

  desktopItem = makeDesktopItem {
    name = pname;
    exec = "t3code %U";
    desktopName = "T3 Code";
    comment = "AI code editor";
    icon = pname;
    terminal = false;
    mimeTypes = [ "x-scheme-handler/t3code" ];
    categories = [
      "Development"
      "IDE"
    ];
    startupNotify = false;
  };
in
# Do not use appimageTools.wrapType2: agents inherit its bubblewrap sandbox, where
# sudo cannot gain privileges and ssh rejects the root-owned ~/.ssh/config.
stdenv.mkDerivation {
  inherit pname version;

  src = appimageTools.extractType2 {
    inherit pname version;
    src = fetchurl {
      url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/T3-Code-Nightly-x86_64.AppImage";
      inherit hash;
    };
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    cairo
    cups
    dbus
    expat
    glib
    gsettings-desktop-schemas
    gtk3
    libgbm
    libsecret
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
    vulkan-loader
  ];

  # Electron opens these at run time. An rpath keeps them out of the agents' environment.
  runtimeDependencies = [
    gdk-pixbuf
    libdrm
    libGL
    libnotify
    libpulseaudio
    libsecret
    libva
    pciutils
    pipewire
    systemdLibs
    vulkan-loader
  ];

  # Node modules also ship musl builds, which glibc systems never load.
  autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib"
    cp -r . "$out/lib/t3code"
    chmod -R u+w "$out/lib/t3code"
    rm -r "$out/lib/t3code/"{AppRun,usr,.DirIcon,t3code.png,t3code.desktop,libvulkan.so.1}
    ln -s "${lib.getLib vulkan-loader}/lib/libvulkan.so.1" "$out/lib/t3code/"

    makeWrapper "$out/lib/t3code/t3code" "$out/bin/t3code" \
      --set-default T3CODE_DESKTOP_LAUNCHER_PATH "$out/bin/t3code" \
      --prefix XDG_DATA_DIRS : "$GSETTINGS_SCHEMAS_PATH" \
      --run '
        # T3 Code removes library paths below APPDIR from the environment of agents
        # and terminals. The other libraries of host-nvidia-env.nix are in its rpath.
        if [[ "''${LD_LIBRARY_PATH:-}" == "''${XDG_RUNTIME_DIR:-}/nix-host-nvidia":* ]]; then
          export APPDIR="$XDG_RUNTIME_DIR/nix-host-nvidia"
          export LD_LIBRARY_PATH="$APPDIR"
        fi' \
      --suffix PATH : "${
        lib.makeBinPath [
          desktop-file-utils
          xdg-utils
        ]
      }"

    install -Dm444 "${desktopItem}/share/applications/t3code.desktop" \
      "$out/share/applications/t3code.desktop"
    install -Dm444 usr/share/icons/hicolor/512x512/apps/t3code.png \
      "$out/share/icons/hicolor/512x512/apps/t3code.png"

    runHook postInstall
  '';

  meta = {
    description = "AI code editor";
    homepage = "https://github.com/pingdotgg/t3code";
    mainProgram = "t3code";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
