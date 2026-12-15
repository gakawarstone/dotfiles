{ pkgs }:
let
  python = pkgs.python3.withPackages (ps: [ ps.pillow ]);
  path = pkgs.lib.makeBinPath [
    python
    pkgs.networkmanager
    pkgs.openconnect
    pkgs.iproute2
    pkgs.foot
    pkgs.glib
    pkgs.pulseaudio
    pkgs.fd
  ];
in
pkgs.symlinkJoin {
  name = "quickshell-with-effects";
  paths = [ pkgs.quickshell ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  passthru = { inherit python; };
  postBuild = ''
    for command in quickshell qs; do
      wrapProgram "$out/bin/$command" \
        --prefix PATH : "${path}" \
        --prefix QML_IMPORT_PATH : "${pkgs.qt6.qt5compat}/lib/qt-6/qml"
    done
    PATH='${path}' command -v parec
  '';
}
