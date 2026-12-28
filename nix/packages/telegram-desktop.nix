{
  alsa-lib,
  autoPatchelfHook,
  dbus,
  enchant_2,
  fetchFromGitHub,
  fetchurl,
  geoclue2,
  glib-networking,
  gtk3,
  lib,
  libGL,
  libdrm,
  libgbm,
  libpulseaudio,
  libva,
  libvdpau,
  libx11,
  libxcb,
  libxcb-keysyms,
  makeWrapper,
  pango,
  patchelfUnstable,
  pipewire,
  stdenv,
  systemdLibs,
  vulkan-loader,
  wayland,
  webkitgtk_4_1,
  wrapGAppsHook3,
  xkeyboard-config,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "telegram-desktop";
  version = "7.5.4";

  src = fetchurl {
    url = "https://github.com/telegramdesktop/tdesktop/releases/download/v${finalAttrs.version}/td-setup-linux-x64-${finalAttrs.version}.tar.xz";
    hash = "sha256-kEMUYKgJR4U85LWXTaOzD627uJaFVK4l2qW0MQDY2vk=";
  };
  # The archive has no desktop entry, D-Bus service or icons.
  resources = fetchFromGitHub {
    owner = "telegramdesktop";
    repo = "tdesktop";
    tag = "v${finalAttrs.version}";
    sparseCheckout = [
      "Telegram/Resources/art"
      "lib/xdg"
    ];
    hash = "sha256-JWZi6Vw4O6GRgUs+PKFIyMNHEgxNF56U90VpORCrTFY=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    # The default patchelf moves code out of the executable segment.
    patchelfUnstable
    wrapGAppsHook3
  ];
  buildInputs = [
    alsa-lib
    dbus
    glib-networking
    libpulseaudio
    pango
    pipewire
  ];
  # Opened at run time.
  appendRunpaths = [
    (lib.makeLibraryPath [
      enchant_2
      geoclue2
      gtk3
      libGL
      libdrm
      libgbm
      libva
      libvdpau
      libx11
      libxcb
      libxcb-keysyms
      systemdLibs
      vulkan-loader
      wayland
      webkitgtk_4_1
    ])
  ];

  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    app="$out/lib/telegram-desktop"
    mkdir -p "$app/externalupdater.d"
    cp -r Telegram TelegramHelpers "$app"
    # Turns off self-updates and the launchers Telegram writes to the home directory.
    echo "$app/Telegram" > "$app/externalupdater.d/nix"

    install -Dm644 "$resources/lib/xdg/org.telegram.desktop.desktop" -t "$out/share/applications"
    install -Dm644 "$resources/lib/xdg/org.telegram.desktop.service" -t "$out/share/dbus-1/services"
    substituteInPlace "$out/share/dbus-1/services/org.telegram.desktop.service" \
      --replace-fail "@CMAKE_INSTALL_FULL_BINDIR@" "$out/bin"
    for size in 16 32 48 64 128 256 512; do
      install -Dm644 "$resources/Telegram/Resources/art/icon$size.png" \
        "$out/share/icons/hicolor/''${size}x$size/apps/org.telegram.desktop.png"
    done
    runHook postInstall
  '';

  preFixup = ''
    # The bundled libxkbcommon looks in /usr/share/X11/xkb on Wayland.
    makeWrapper "$app/Telegram" "$out/bin/Telegram" "''${gappsWrapperArgs[@]}" \
      --set-default XKB_CONFIG_ROOT "${xkeyboard-config}/share/X11/xkb"
  '';

  meta = {
    description = "Telegram Desktop, the official build";
    homepage = "https://desktop.telegram.org";
    license = lib.licenses.gpl3Only;
    mainProgram = "Telegram";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
