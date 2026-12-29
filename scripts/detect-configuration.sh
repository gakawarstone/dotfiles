#!/usr/bin/env bash
# Prints the flake configuration for this machine: the host from nix/hosts on
# NixOS, gws@arch on Arch. Fails when neither fits, so nothing is guessed.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
root=${DOTFILES_TEST_ROOT:-}

fail() {
    printf 'Cannot choose a configuration: %s\n' "$1" >&2
    printf 'Pass it explicitly, for example CONFIGURATION=gklaptop or CONFIGURATION=gws@arch.\n' >&2
    exit 1
}

[[ -r $root/etc/os-release ]] || fail '/etc/os-release is missing.'
# shellcheck source=/dev/null
systems=$(ID='' ID_LIKE=''; . "$root/etc/os-release"; printf ' %s %s ' "$ID" "$ID_LIKE")

case $systems in
    *' nixos '*)
        host=
        [[ ! -r $root/etc/hostname ]] || read -r host < "$root/etc/hostname" || true
        host=${host:-$(uname -n)}
        if [[ $host == gklaptop && -f $root/etc/dotfiles/full-disk ]]; then
            host=gklaptop-full-disk
        fi
        [[ $host =~ ^[a-zA-Z0-9-]+$ && -d $repo_dir/nix/hosts/$host ]] ||
            fail "this NixOS machine is called '$host', and nix/hosts has no such host."
        printf '%s\n' "$host"
        ;;
    *' arch '*) printf 'gws@arch\n' ;;
    *) fail "this system is neither NixOS nor Arch Linux." ;;
esac
