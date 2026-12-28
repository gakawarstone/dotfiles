# The official build, prepared like firefox-bin in nixpkgs.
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

  version ? "1.28b",
  hash ? "sha256-QMi/jKUCfew2/aqs9FW3c9GVdoXotcYg8vXD4VxZbaQ=",
}:

let
  libName = "zen-${version}";

  unwrapped = stdenv.mkDerivation {
    pname = "zen-browser-unwrapped";
    inherit version;

    src = fetchurl {
      url = "https://github.com/zen-browser/desktop/releases/download/${version}/zen.linux-x86_64.tar.xz";
      inherit hash;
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
    # Firefox processes relocations from a fixed offset itself.
    patchelfFlags = [ "--no-clobber-old-sections" ];

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib" "$out/bin"
      cp -r . "$out/lib/${libName}"
      ln -s "$out/lib/${libName}/zen" "$out/bin/zen"
      runHook postInstall
    '';

    passthru = {
      applicationName = "Zen Browser";
      binaryName = "zen";
      inherit gtk3 libName;
      ffmpegSupport = true;
      gssSupport = true;
    };

    meta = {
      description = "Firefox-based browser with vertical tabs and workspaces";
      homepage = "https://zen-browser.app/";
      license = lib.licenses.mpl20;
      mainProgram = "zen";
      platforms = [ "x86_64-linux" ];
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    };
  };
in
# The wrapper turns off profiles for each installation path. Zen would otherwise
# start with an empty profile after every update, because its store path changes.
wrapFirefox unwrapped {
  pname = "zen-browser";
  nameSuffix = "-browser";
  # /etc/zen/policies/policies.json replaces these.
  extraPolicies = {
    DisableAppUpdate = true;
    DefaultSerialGuardSetting = 3;
  };
}
