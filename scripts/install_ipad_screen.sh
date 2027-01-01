#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/sunshine-ipad"

case "${1:-}" in
    ""|--configure-only) ;;
    *) printf 'Usage: %s [--configure-only]\n' "$0" >&2; exit 1 ;;
esac
[[ $EUID -ne 0 ]] || { printf 'Run as your desktop user, without sudo.\n' >&2; exit 1; }

if [[ "${1:-}" != --configure-only ]]; then
    command -v sunshine >/dev/null || {
        printf 'Sunshine comes from Nix. Run make switch first.\n' >&2; exit 1;
    }
    # steam-devices gives the desktop user access to /dev/uinput, which
    # Sunshine needs for touch and keyboard input.
    sudo pacman -S --needed steam-devices
    # ipad-touch reads the mouse that Sunshine creates for Moonlight.
    sudo install -m 644 "$repo_dir/configs/sunshine-ipad/60-ipad-touch.rules" /etc/udev/rules.d/
    sudo udevadm control --reload
    sudo udevadm trigger --subsystem-match=input --action=change
fi

mkdir -p "$HOME/.local/bin" "$config_dir/credentials"
chmod 700 "$config_dir" "$config_dir/credentials"
target="$HOME/.local/bin/ipad-screen"
if [[ -e "$target" || -L "$target" ]]; then
    [[ $(readlink -f "$target") == "$repo_dir/bins/ipad-screen" ]] || {
        printf 'Refusing to overwrite existing %s\n' "$target" >&2; exit 1;
    }
else
    ln -s "$repo_dir/bins/ipad-screen" "$target"
fi

if [[ ! -e "$config_dir/sunshine.conf" ]]; then
    cp "$repo_dir/configs/sunshine-ipad/sunshine.conf" "$config_dir/sunshine.conf"
    # Explicit paths keep pairing state and keys out of the default Sunshine
    # profile and out of this repository.
    {
        printf '\nfile_apps = %s/apps.json\n' "$config_dir"
        printf 'file_state = %s/sunshine_state.json\n' "$config_dir"
        printf 'log_path = %s/sunshine.log\n' "$config_dir"
        printf 'pkey = %s/credentials/cakey.pem\n' "$config_dir"
        printf 'cert = %s/credentials/cacert.pem\n' "$config_dir"
    } >> "$config_dir/sunshine.conf"
fi
if [[ ! -e "$config_dir/apps.json" ]]; then
    cp "$repo_dir/configs/sunshine-ipad/apps.json" "$config_dir/apps.json"
fi
chmod 600 "$config_dir/sunshine.conf" "$config_dir/apps.json"

hypr_dir="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
[[ -r "$hypr_dir/ipad.lua" ]] || {
    printf 'Expected the dotfiles Hyprland config at %s.\n' "$hypr_dir" >&2; exit 1;
}
printf 'Configured. Start with: %s on\n' "$target"
if [[ "${1:-}" != --configure-only ]]; then
    if [[ ! -r /dev/uinput || ! -w /dev/uinput ]]; then
        printf 'Sunshine needs access to /dev/uinput. Log out and back in after installation.\n'
    fi
    "$target" on
fi
