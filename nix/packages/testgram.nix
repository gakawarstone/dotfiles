{
  fetchFromGitHub,
  lib,
  python313Packages,
}:

python313Packages.buildPythonApplication {
  pname = "testgram";
  version = "0.1.0-unstable-2026-11-30";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "gakawarstone";
    repo = "testgram";
    rev = "541b96aad08a0371dbd4f03e42c13b4a127c21e9";
    hash = "sha256-tDEtKR1TjvyIUyPe7SHKmDrvxNMmeU6lVcL/uw2vIHU=";
  };

  # The repository tracks an outdated build directory, which setuptools would
  # install instead of the current sources.
  postPatch = ''
    rm -r build
  '';

  build-system = [ python313Packages.setuptools ];

  dependencies = with python313Packages; [
    aiohttp
    pyyaml
  ];

  nativeCheckInputs = [ python313Packages.unittestCheckHook ];
  unittestFlags = [
    "-s"
    "tests"
  ];

  pythonImportsCheck = [ "testgram" ];

  meta = {
    description = "Run end-to-end scenarios for Telegram bots against a local Bot API";
    homepage = "https://github.com/gakawarstone/testgram";
    mainProgram = "testgram";
  };
}
