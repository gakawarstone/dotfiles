#!/usr/bin/env bash
set -eu

dir=$1
source=$2
mode=${3:-check}
legacy_link=${4:-}
if [ ! -f "$source" ]; then
    echo "herdr: writable config source is missing: $source" >&2
    exit 1
fi
if [ -L "$dir" ]; then
    source_dir=$(realpath -e -- "$(dirname -- "$source")")
    if [ "$(readlink -- "$dir")" != "$legacy_link" ] ||
        [ "$(realpath -e -- "$dir" || true)" != "$source_dir" ]; then
        echo "herdr: preserve the linked configuration directory before activation" >&2
        exit 1
    fi

    shopt -s dotglob nullglob
    for path in "$source_dir"/*; do
        if [ -S "$path" ]; then
            echo "herdr: stop Herdr before migrating its configuration directory ($path)" >&2
            exit 1
        fi
    done
    if [ "$mode" = migrate ]; then
        staged=$(mktemp -d -- "$(dirname -- "$dir")/.herdr.XXXXXX")
        trap 'rm -rf -- "$staged"' EXIT
        mkdir -m 700 -- "$staged/runtime"
        for path in "$source_dir"/*; do
            case "${path##*/}" in config.toml|.gitignore|*.sock*) continue ;; esac
            cp -a -- "$path" "$staged/runtime/"
        done
        # Exchange the old link and the staged directory in a single rename.
        mv --exchange --no-copy -T -- "$staged/runtime" "$dir"
    fi
    exit 0
fi
if [ -e "$dir" ] && [ ! -d "$dir" ]; then
    echo "herdr: preserve $dir before activation" >&2
    exit 1
fi
path="$dir/config.toml"
if [ -e "$path" ] || [ -L "$path" ]; then
    target=$(readlink "$path" || true)
    case "$target" in
        /nix/store/*-home-manager-files/*/herdr/config.toml) ;;
        *) echo "herdr: preserve $path before activation" >&2; exit 1 ;;
    esac
fi
