# CPython from nixpkgs that can also load prebuilt wheels. They expect the
# system's libstdc++ and zlib, which a Python from Nix does not search for.
# Loading both with the interpreter avoids LD_LIBRARY_PATH, which would leak into
# every program that Python starts.
{
  lib,
  patchelf,
  runCommand,
  stdenv,
  zlib,
  python,
  # Whether to provide `python` and `python3` besides `python3.x`.
  unversioned ? true,
}:
let
  command = "python${python.pythonVersion}";
in
runCommand "${python.name}-for-wheels"
  {
    nativeBuildInputs = [ patchelf ];
    inherit (python) version;
    meta = {
      inherit (python.meta) description license;
      mainProgram = command;
    };
  }
  ''
    mkdir -p "$out/bin"
    ln -s ${python}/{include,lib} "$out"
    install -m 755 ${python}/bin/${command} "$out/bin/${command}"
    patchelf \
      --add-needed libstdc++.so.6 \
      --add-needed libz.so.1 \
      --add-rpath ${
        lib.makeLibraryPath [
          stdenv.cc.cc
          zlib
        ]
      } \
      "$out/bin/${command}"
    ${lib.optionalString unversioned ''
      ln -s ${command} "$out/bin/python3"
      ln -s ${command} "$out/bin/python"
    ''}
    "$out/bin/${command}" -c 'import ctypes, ssl, sqlite3; ctypes.CDLL("libstdc++.so.6"); ctypes.CDLL("libz.so.1")'
  ''
