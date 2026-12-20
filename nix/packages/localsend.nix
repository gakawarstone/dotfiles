{
  localsend,
  jq,
  mesa,
  stdenv,
}:
localsend.overrideAttrs (old: {
  postPatch = old.postPatch + ''
    patch -p1 < ${./localsend-catppuccin.patch}
    patch -p1 < ${./localsend-tray.patch}
    cp ${./localsend-tray.dart} lib/provider/network/server/controller/localsend-tray.dart
  '';

  postFixup = (old.postFixup or "") + ''
    desktop="$out/share/applications/localsend.desktop"
    mv "$out/share/applications/LocalSend.desktop" "$desktop"
    substituteInPlace "$desktop" --replace-fail 'Exec=localsend_app' "Exec=$out/bin/localsend"

    cat > "$out/bin/localsend" <<'SCRIPT'
    #!${stdenv.shell}
    set -eu
    if [[ -f /etc/arch-release ]]; then
      export __EGL_VENDOR_LIBRARY_DIRS=${mesa}/share/glvnd/egl_vendor.d
      export LD_LIBRARY_PATH="${mesa}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    fi
    dir="''${XDG_DATA_HOME:-$HOME/.local/share}/org.localsend.localsend_app"
    prefs="$dir/shared_preferences.json"
    mkdir -p "$dir"
    case "$(readlink "''${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-theme/current" || true)" in
      latte) mode=light color=8839ef ;;
      *) mode=dark color=cba6f7 ;;
    esac
    tmp=$(mktemp "$dir/.theme.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    input="$prefs"
    if [[ ! -e "$prefs" ]]; then input=/dev/null; fi
    ${jq}/bin/jq -es --arg mode "$mode" --arg color "$color" '
      (.[0] // {}) + {"flutter.ls_theme": $mode, "flutter.ls_color": "custom", "flutter.ls_custom_color": $color}
    ' "$input" > "$tmp"
    mv "$tmp" "$prefs"
    exec @out@/bin/localsend_app "$@"
    SCRIPT
    substituteInPlace "$out/bin/localsend" --replace-fail '@out@' "$out"
    chmod +x "$out/bin/localsend"
  '';
})
