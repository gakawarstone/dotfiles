{
  fetchFromGitHub,
  lib,
  makeWrapper,
  python3,
  runCommand,
  stdenvNoCC,
}:

let
  # Arch has no /run/opengl-driver. This link dangles on NixOS, where it is skipped.
  archNvml = runCommand "arch-nvml" { } ''
    mkdir "$out"
    ln -s /usr/lib/libnvidia-ml.so.1 "$out"
  '';
in

stdenvNoCC.mkDerivation {
  pname = "omaenergy";
  version = "1.2.7";

  src = fetchFromGitHub {
    owner = "kevzakaria";
    repo = "omarchy-energy-meter";
    rev = "095e39548a534d73f392a94b5f3d435d3d5748d4";
    hash = "sha256-gy5pgrqaWXO3j++iTY9wd7OSJ6IRjjqW6+Du4B9jigo=";
  };

  patches = [ ./omaenergy-nvidia.patch ];
  nativeBuildInputs = [ makeWrapper ];
  nativeCheckInputs = [ python3 ];
  doCheck = true;

  checkPhase = ''
    runHook preCheck
    python3 ${./omaenergy-nvml-test.py} bin/omaenergy
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/omaenergy "$out/libexec/omaenergy"
    substituteInPlace "$out/libexec/omaenergy" \
      --replace-fail '#!/usr/bin/python3' '#!${python3}/bin/python3'
    makeWrapper "$out/libexec/omaenergy" "$out/bin/omaenergy" \
      --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib:${archNvml}
    runHook postInstall
  '';

  meta = {
    description = "Energy Meter sampler and command-line interface";
    homepage = "https://github.com/kevzakaria/omarchy-energy-meter";
    license = lib.licenses.mit;
    mainProgram = "omaenergy";
    platforms = lib.platforms.linux;
  };
}
