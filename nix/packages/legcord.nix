{
  coreutils,
  legcord,
  makeWrapper,
  symlinkJoin,
}:

symlinkJoin {
  inherit (legcord) name version meta;
  paths = [ legcord ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    # Arch has no /run/opengl-driver. Expose only the host NVIDIA libraries: Legcord
    # passes its environment to host programs such as xdg-open, which break with Nix libc.
    # Link them at launch because their names contain the driver version.
    wrapProgram "$out/bin/legcord" --run '
      if [[ -f /etc/arch-release && -e /usr/lib/libEGL_nvidia.so.0 && -n "''${XDG_RUNTIME_DIR:-}" ]]; then
        driver="$XDG_RUNTIME_DIR/legcord-nvidia"
        if ${coreutils}/bin/mkdir -p "$driver/gbm" &&
          ${coreutils}/bin/ln -sf -t "$driver" /usr/lib/lib*nvidia*.so* /usr/lib/libcuda.so* /usr/lib/libnvcuvid.so* &&
          ${coreutils}/bin/ln -sf -t "$driver/gbm" /usr/lib/gbm/nvidia-drm_gbm.so; then
          export __EGL_VENDOR_LIBRARY_DIRS=/usr/share/glvnd/egl_vendor.d
          export GBM_BACKENDS_PATH="$driver/gbm"
          export LD_LIBRARY_PATH="$driver''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        fi
      fi'
  '';
}
