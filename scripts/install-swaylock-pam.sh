#!/usr/bin/env bash
set -euo pipefail

policy=$(dirname "$0")/../configs/swaylock/arch.pam
target=/etc/pam.d/swaylock

if [[ ! -f $target || -L $target ]]; then
    echo "Expected a regular file at $target. Install Arch's swaylock first." >&2
    exit 1
fi
cmp -s "$policy" "$target" && exit 0

# Only replace Arch's stock login include. Keep custom PAM rules intact.
if [[ $(awk '!/^[[:space:]]*(#|$)/ { $1=$1; print }' "$target") != 'auth include login' ]]; then
    echo "Custom PAM rules in $target. Review them before installing $policy." >&2
    exit 1
fi

tmp=$(mktemp "$target.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
install -m 0644 "$policy" "$tmp"
mv -T "$tmp" "$target"
