#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 || ( $1 != save && $1 != restore ) || ! $2 =~ ^\.pre-[a-zA-Z0-9._-]+$ ]]; then
    printf 'Usage: bash %s {save|restore} .pre-SUFFIX PATH...\n' "$0" >&2
    exit 2
fi

action=$1
suffix=$2
shift 2
cd -P -- "$HOME"

exists() { [[ -e $1 || -L $1 ]]; }
fail() { printf '%s\n' "$*" >&2; exit 1; }

# Validate the entire list before touching any path.
for path in "$@"; do
    case "/$path/" in
        *//*|*/../*|*/./*|*"$suffix"/) fail "Expected a path relative to HOME: $path" ;;
    esac
    parent=$(dirname -- "$path")
    [[ $(realpath -m -- "$parent") == "$(realpath -ms -- "$parent")" ]] \
        || fail "Parent contains a symlink: $path"
    for other in "$@"; do
        [[ $other != "$path/"* ]] || fail "Paths overlap: $path and $other"
    done
done

restore_path() (
    path=$1
    backup=$2
    parent=$(dirname -- "$path")
    mkdir -p -- "$parent" || exit 1
    temporary=$(mktemp -d -- "$parent/.dotfiles-restore.XXXXXX") || exit 1
    trap 'rm -rf -- "$temporary"' EXIT
    cp -aT -- "$backup" "$temporary/path" || exit 1
    mv -T --update=none-fail -- "$temporary/path" "$path"
)

if [[ $action == save ]]; then
    for path in "$@"; do
        if exists "$path$suffix" && exists "$path"; then
            fail "Both the original and its backup exist: $path"
        fi
        if ! exists "$path" && ! exists "$path$suffix"; then
            fail "Nothing to save: $path"
        fi
    done
    for path in "$@"; do
        if exists "$path"; then
            mv -T --update=none-fail -- "$path" "$path$suffix"
            printf 'Saved %s\n' "$path$suffix"
        else
            printf 'Already saved %s\n' "$path$suffix"
        fi
    done
    exit 0
fi

status=0
for path in "$@"; do
    backup=$path$suffix
    if ! exists "$backup"; then
        printf 'Missing backup: %s\n' "$backup" >&2
        status=1
    elif exists "$path"; then
        printf 'Kept existing %s; compare it with %s\n' "$path" "$backup"
    elif restore_path "$path" "$backup"; then
        printf 'Restored %s\n' "$path"
    else
        printf 'Could not restore %s\n' "$path" >&2
        status=1
    fi
done
exit "$status"
