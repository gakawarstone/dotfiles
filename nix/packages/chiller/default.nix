{
  autoPatchelfHook,
  dbus,
  fetchFromGitHub,
  fontconfig,
  gradle_9,
  imagemagick,
  jdk21,
  lib,
  libGL,
  libx11,
  makeDesktopItem,
  makeWrapper,
  ripgrep,
  stdenv,
  unzip,
}:

let
  gradle = gradle_9.override { java = jdk21; };

  desktopItem = makeDesktopItem {
    name = "chiller";
    exec = "chiller";
    desktopName = "Chiller";
    comment = "Coding agent for local models";
    icon = "chiller";
    categories = [ "Development" ];
    startupWMClass = "dev-chiller-app-MainKt";
  };
in
# Upstream publishes installers for macOS and Windows only.
stdenv.mkDerivation (finalAttrs: {
  pname = "chiller";
  version = "1.4.0-rc.1";

  src = fetchFromGitHub {
    owner = "Damirka1";
    repo = "Chiller";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Nz+RSvdWcFevc5VU8GKaowD7nKn9eL/emxbECWd7Gxc=";
  };

  # The build reads the commit from Git, which the source archive lacks.
  postPatch = ''
    substituteInPlace app-desktop/build.gradle.kts \
      --replace-fail 'git("log", "-1", "--format=%cs")' 'provider { "2026-11-26" }'
    cat >> app-desktop/build.gradle.kts <<'EOF'
    tasks.register<Sync>("nixClasspath") {
        duplicatesStrategy = DuplicatesStrategy.FAIL
        from(tasks.named("jar"), configurations.named("runtimeClasspath"))
        into(layout.buildDirectory.dir("nix-classpath"))
    }
    EOF
  '';

  nativeBuildInputs = [
    autoPatchelfHook
    gradle
    imagemagick
    makeWrapper
    unzip
  ];
  buildInputs = [
    fontconfig
    libGL
    libx11
    stdenv.cc.cc.lib
  ];
  # Skiko loads libdbus at run time to follow the desktop's light or dark theme.
  appendRunpaths = [ "${lib.getLib dbus}/lib" ];

  # Refresh deps.json after an update:
  #   $(nix build --no-link --print-out-paths .#chiller.updateDeps)
  mitmCache = gradle.fetchDeps {
    inherit (finalAttrs) pname;
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };

  env.GITHUB_SHA = "9c3b6cc81621";
  gradleFlags = [ "-PchillerDisplayVersion=${finalAttrs.version}" ];
  gradleBuildTask = ":app-desktop:nixClasspath";
  gradleUpdateTask = finalAttrs.gradleBuildTask;
  passthru.updateDeps = finalAttrs.mitmCache.updateScript;

  installPhase = ''
    runHook preInstall
    share="$out/share/chiller"
    mkdir -p "$share/resources/tools" "$share/native"
    cp -r app-desktop/build/nix-classpath "$share/lib"
    unzip -j "$share"/lib/skiko-awt-runtime-linux-x64-*.jar libskiko-linux-x64.so -d "$share/native"
    ln -s ${lib.getExe ripgrep} "$share/resources/tools/rg"
    mkdir -p "$out/share/icons/hicolor/512x512/apps"
    magick app-desktop/src/main/resources/chiller-icon.png -resize 512x512 \
      "$out/share/icons/hicolor/512x512/apps/chiller.png"
    install -Dm644 LICENSE -t "$out/share/licenses/chiller"
    install -Dm644 ${desktopItem}/share/applications/chiller.desktop -t "$out/share/applications"
    makeWrapper ${lib.getExe' jdk21 "java"} "$out/bin/chiller" \
      --add-flags "--enable-native-access=ALL-UNNAMED" \
      --add-flags "-Dcompose.application.configure.swing.globals=true" \
      --add-flags "-Dcompose.application.resources.dir=$share/resources" \
      --add-flags "-Dskiko.library.path=$share/native" \
      --add-flags "-cp '$share/lib/*' dev.chiller.app.MainKt"
    runHook postInstall
  '';

  meta = {
    description = "Desktop coding agent for local and hosted models";
    homepage = "https://github.com/Damirka1/Chiller";
    license = lib.licenses.asl20;
    mainProgram = "chiller";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
      binaryNativeCode
    ];
  };
})
