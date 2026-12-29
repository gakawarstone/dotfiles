#!/usr/bin/env bash
set -eu

# Usage: check-ps5-targets.sh HOME PATH...
# Each path must be free, a Home Manager link, or a link into ~/dotfiles.
home=$1
shift
for relative in "$@"; do
    target="$home/$relative"
    case "$relative" in
        .local/bin/*) source="$home/dotfiles/bins/${relative##*/}" ;;
        *) source="$home/dotfiles/configs/ps5-pro/$relative" ;;
    esac
    if [ ! -f "$source" ]; then
        echo "ps5: source missing: $source" >&2
        exit 1
    fi
    if [[ $relative == .local/bin/* && ! -x $source ]]; then
        echo "ps5: launcher is not executable: $source" >&2
        exit 1
    fi
    if [ -L "$(dirname "$target")" ]; then
        echo "ps5: preserve the linked parent directory of $target" >&2
        exit 1
    fi
    if [ -e "$target" ] || [ -L "$target" ]; then
        link=$(readlink "$target" || true)
        case "$link" in
            /nix/store/*-home-manager-files/"$relative"|"$source") ;;
            *) echo "ps5: preserve $target before activation" >&2; exit 1 ;;
        esac
    fi
done
