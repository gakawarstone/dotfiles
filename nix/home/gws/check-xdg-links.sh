#!/usr/bin/env bash
set -eu

relative=.local/share/applications/foot-directory.desktop
target="$1/$relative"
if [ -L "$(dirname "$target")" ]; then
    echo "xdg: preserve the linked parent directory of $target" >&2
    exit 1
fi
if [ -e "$target" ] || [ -L "$target" ]; then
    link=$(readlink "$target" || true)
    case "$link" in
        /nix/store/*-home-manager-files/"$relative") ;;
        *) echo "xdg: preserve $target before activation" >&2; exit 1 ;;
    esac
fi
