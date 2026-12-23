#!/usr/bin/env bash
set -eu

# Usage: check-secret-targets.sh KEY_FILE SECRETS_DIR TARGET...
# sops-nix replaces regular files without a backup. Stop before it does, and
# before a missing key leaves the targets without any content.
key=$1
secrets=$2
shift 2

if [[ ! -r $key ]]; then
    echo "Restore the SOPS age key to $key before activation" >&2
    exit 1
fi
for path in "$@"; do
    if [[ -e $path || -L $path ]]; then
        case "$(readlink -- "$path" || true)" in
            "$secrets"/*) ;;
            *) echo "Compare $path with its SOPS secret and move it away before activation" >&2; exit 1 ;;
        esac
    fi
done
