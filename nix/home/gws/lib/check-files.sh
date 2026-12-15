#!/usr/bin/env bash
set -eu

# Home Manager may leave identical Stow files in place. Check links themselves,
# including dangling ones, and never write through a folded parent directory.
home=$1
shift
for relative in "$@"; do
    path="$home/$relative"
    parent=${path%/*}
    while [[ $parent != "$home" ]]; do
        if [[ -L $parent || ( -e $parent && ! -d $parent ) ]]; then
            echo "Preserve and unfold $parent before activation" >&2
            exit 1
        fi
        parent=${parent%/*}
    done
    if [[ -e $path || -L $path ]]; then
        case "$(readlink -- "$path" || true)" in
            /nix/store/*-home-manager-files/"$relative") ;;
            *) echo "Preserve $path and release it from Stow before activation" >&2; exit 1 ;;
        esac
    fi
done
