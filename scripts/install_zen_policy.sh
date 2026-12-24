#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [[ "$1" != /* ]]; then
    echo "Usage: sudo $0 /absolute/path/to/policies.json" >&2
    exit 2
fi
source=$1
root=${ZEN_POLICY_TEST_ROOT:-}
if [ -n "$root" ] && [[ "$root" != /* ]]; then
    echo "Test root must be an absolute path" >&2
    exit 2
fi
if [ -z "$root" ] && [ "$(id -u)" -ne 0 ]; then
    echo "Run as root to install the system policy" >&2
    exit 1
fi
if [ ! -f "$source" ]; then
    echo "Policy source is missing: $source" >&2
    exit 1
fi
# Zen reads this file instead of the one in /opt/zen-browser-bin/distribution.
install_dir="$root/etc/zen/policies"
target="$install_dir/policies.json"
for dir in "$root/etc/zen" "$install_dir"; do
    if [ -L "$dir" ] || { [ -e "$dir" ] && [ ! -d "$dir" ]; }; then
        echo "Refusing to use non-directory or linked policy directory: $dir" >&2
        exit 1
    fi
done
if [ -e "$target" ] || [ -L "$target" ]; then
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then
        echo "Zen policy already linked"
        exit 0
    fi
    echo "Refusing to replace existing Zen policy: $target" >&2
    exit 1
fi
mkdir -p "$install_dir"
ln -s "$source" "$target"
echo "Zen policy linked: $target"
