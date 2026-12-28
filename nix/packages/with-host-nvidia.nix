# Wraps a package's main program so it finds the host NVIDIA driver on Arch.
{
  callPackage,
  makeWrapper,
  symlinkJoin,
}:

package:
symlinkJoin {
  inherit (package) name version meta;
  passthru = package.passthru or { };
  paths = [ package ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/${package.meta.mainProgram}" --run '
      ${callPackage ./host-nvidia-env.nix { }}'

    # D-Bus activation names the original program, which would skip the wrapper.
    for service in "$out"/share/dbus-1/services/*.service; do
      [[ -e "$service" ]] || continue
      substitute "$service" "$service.wrapped" --replace-quiet "${package}/bin/" "$out/bin/"
      mv -f "$service.wrapped" "$service"
    done
  '';
}
