# The official build of Zen, which nixpkgs does not package. It follows the
# recipe of firefox-bin. Take the hash of a new version from
# nix store prefetch-file <url>.
{
  adwaita-icon-theme,
  alsa-lib,
  autoPatchelfHook,
  curl,
  dbus-glib,
  fetchurl,
  gtk3,
  lib,
  libva,
  libxtst,
  patchelfUnstable,
  pciutils,
  pipewire,
  stdenv,
  wrapFirefox,
  wrapGAppsHook3,
}:
let
  version = "1.28b";
  libName = "zen-${version}";

  unwrapped = stdenv.mkDerivation {
    pname = "zen-browser-unwrapped";
    inherit version;

    src = fetchurl {
      url = "https://github.com/zen-browser/desktop/releases/download/${version}/zen.linux-x86_64.tar.xz";
      hash = "sha256-QMi/jKUCfew2/aqs9FW3c9GVdoXotcYg8vXD4VxZbaQ=";
    };

    nativeBuildInputs = [
      autoPatchelfHook
      patchelfUnstable
      wrapGAppsHook3
    ];
    buildInputs = [
      adwaita-icon-theme
      alsa-lib
      dbus-glib
      gtk3
      libxtst
    ];
    runtimeDependencies = [
      curl
      libva.out
      pciutils
    ];
    appendRunpaths = [ "${pipewire}/lib" ];
    # Firefox processes its relocations from a fixed offset.
    patchelfFlags = [ "--no-clobber-old-sections" ];

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib/${libName}" "$out/bin"
      cp -r * "$out/lib/${libName}"
      ln -s "$out/lib/${libName}/zen" "$out/bin/zen"
      for size in 16 32 48 64 128; do
        install -Dm444 "browser/chrome/icons/default/default$size.png" \
          "$out/share/icons/hicolor/''${size}x$size/apps/zen.png"
      done
      runHook postInstall
    '';

    passthru = {
      applicationName = "Zen Browser";
      binaryName = "zen";
      ffmpegSupport = true;
      gssSupport = true;
      inherit gtk3 libName;
    };

    meta = {
      description = "Firefox-based browser with vertical tabs and workspaces";
      homepage = "https://zen-browser.app/";
      license = lib.licenses.mpl20;
      mainProgram = "zen";
      platforms = [ "x86_64-linux" ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
in
# The desktop entry is zen.desktop and the window class is zen, as on Arch.
(wrapFirefox unwrapped { pname = "zen-browser"; }).overrideAttrs (old: {
  # The session starts it with the command of the Arch package.
  buildCommand = old.buildCommand + ''
    ln -s zen "$out/bin/zen-browser"
  '';
})
