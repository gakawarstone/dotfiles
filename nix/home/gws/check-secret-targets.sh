#!/usr/bin/env bash
set -eu

# Usage: check-secret-targets.sh KEY_FILE SECRETS_DIR TARGET...
# sops-nix replaces regular files without a backup. Stop before it does. A missing
# key is fine on a new machine, but not once the targets are in use.
key=$1
secrets=$2
shift 2

for path in "$@"; do
    if [[ -e $path || -L $path ]]; then
        if [[ ! -r $key ]]; then
            echo "Restore the SOPS age key to $key before activation" >&2
            exit 1
        fi
        case "$(readlink -- "$path" || true)" in
            "$secrets"/*) ;;
            *) echo "Compare $path with its SOPS secret and move it away before activation" >&2; exit 1 ;;
        esac
    fi
done
[[ -r $key ]] || echo "Secrets stay unavailable until the SOPS age key is in $key" >&2
