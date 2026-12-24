# Wraps a package's main program so it finds the host NVIDIA driver on Arch.
{
  coreutils,
  lib,
  libdrm,
  libgbm,
  libx11,
  libxcb,
  libxext,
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
    # Arch has no /run/opengl-driver. Expose only the host NVIDIA libraries: programs
    # pass their environment to host tools such as xdg-open, which break with Nix libc.
    # Link them at launch because their names contain the driver version.
    # The driver's Wayland support also needs libdrm and libgbm. Its Vulkan library
    # needs libXext, and on X11 it crashes without the libX11 and libxcb extensions.
    wrapProgram "$out/bin/${package.meta.mainProgram}" --run '
      if [[ -f /etc/arch-release && -e /usr/lib/libEGL_nvidia.so.0 && -n "''${XDG_RUNTIME_DIR:-}" ]]; then
        driver="$XDG_RUNTIME_DIR/nix-host-nvidia"
        if ${coreutils}/bin/mkdir -p "$driver/gbm" &&
          ${coreutils}/bin/ln -sf -t "$driver" /usr/lib/lib*nvidia*.so* /usr/lib/libcuda.so* /usr/lib/libnvcuvid.so* &&
          ${coreutils}/bin/ln -sf -t "$driver/gbm" /usr/lib/gbm/nvidia-drm_gbm.so; then
          export __EGL_VENDOR_LIBRARY_DIRS=/usr/share/glvnd/egl_vendor.d
          export GBM_BACKENDS_PATH="$driver/gbm"
          export LD_LIBRARY_PATH="$driver:${
            lib.makeLibraryPath [
              libdrm
              libgbm
              libx11
              libxcb
              libxext
            ]
          }''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        fi
      fi'

    # D-Bus activation names the original program, which would skip the wrapper.
    for service in "$out"/share/dbus-1/services/*.service; do
      [[ -e "$service" ]] || continue
      substitute "$service" "$service.wrapped" --replace-quiet "${package}/bin/" "$out/bin/"
      mv -f "$service.wrapped" "$service"
    done
  '';
}
