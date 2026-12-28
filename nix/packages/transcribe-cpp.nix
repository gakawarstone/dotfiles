# Offline speech recognition for GGUF models as a C library. Uses only the CPU.
{
  cmake,
  fetchFromGitHub,
  lib,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "transcribe-cpp";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "handy-computer";
    repo = "transcribe.cpp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ExSBAUURQoSt5wpiyPzTqJWJgsoa3u36v8/FHhbw3nY=";
  };

  nativeBuildInputs = [ cmake ];

  cmakeFlags = [
    (lib.cmakeBool "TRANSCRIBE_BUILD_SHARED" true)
    (lib.cmakeBool "TRANSCRIBE_BUILD_TESTS" false)
    (lib.cmakeBool "TRANSCRIBE_BUILD_EXAMPLES" false)
    # Any x86-64 CPU since 2013 runs this. ggml turns the instructions off in Nix
    # builds, and then takes several times longer.
    (lib.cmakeBool "GGML_NATIVE" false)
  ]
  ++ map (name: lib.cmakeBool "GGML_${name}" true) [
    "SSE42"
    "AVX"
    "AVX2"
    "BMI2"
    "F16C"
    "FMA"
  ];

  meta = {
    description = "Speech recognition library for GGUF models";
    homepage = "https://github.com/handy-computer/transcribe.cpp";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
})
