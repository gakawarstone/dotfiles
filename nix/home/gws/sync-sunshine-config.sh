#!/usr/bin/env bash
set -euo pipefail

mode=$1
device=$2
config_dir=$3
desired_conf=$4
desired_apps=$5
previous_dir=$6
systemctl=$7
case "$device" in iphone|ipad) ;; *) echo "sunshine: invalid device" >&2; exit 2 ;; esac
case "$mode" in check|apply) ;; *) echo "sunshine-$device: invalid mode" >&2; exit 2 ;; esac
if [ -L "$config_dir" ] || { [ -e "$config_dir" ] && [ ! -d "$config_dir" ]; }; then
    echo "sunshine-$device: configuration directory must be a real directory" >&2
    exit 1
fi

require_stopped() {
    local status
    status=$("$systemctl" --user is-active "$device-screen.service" 2>/dev/null || true)
    case "$status" in
        inactive|failed) ;;
        *) echo "sunshine-$device: stop the service before changing its configuration" >&2; return 1 ;;
    esac
}

if [ "$mode" = apply ] && [ ! -d "$config_dir" ]; then
    require_stopped
    mkdir -p -m 700 -- "$config_dir"
fi
if [ -d "$config_dir" ]; then
    exec {lock_fd}<"$config_dir"
    flock --exclusive "$lock_fd"
fi

updates=()
for name in sunshine.conf apps.json; do
    target="$config_dir/$name"
    case "$name" in sunshine.conf) desired=$desired_conf ;; apps.json) desired=$desired_apps ;; esac
    if [ -L "$target" ] || { [ -e "$target" ] && [ ! -f "$target" ]; }; then
        echo "sunshine-$device: preserve non-regular target: $target" >&2
        exit 1
    fi
    if [ -f "$target" ] && cmp -s "$target" "$desired"; then
        continue
    fi
    if [ -e "$target" ] && { [ -z "$previous_dir" ] || ! cmp -s "$target" "$previous_dir/$name"; }; then
        echo "sunshine-$device: local changes require review: $target" >&2
        exit 1
    fi
    updates+=("$name")
done
if [ "${#updates[@]}" = 0 ]; then
    exit 0
fi
require_stopped
if [ "$mode" = check ]; then
    exit 0
fi

staged=$(mktemp -d -- "$config_dir/.home-manager.XXXXXX")
replacing=false
finish() {
    local status=$? name restore_failed=false
    if [ "$replacing" = true ]; then
        for name in "${updates[@]}"; do
            # A staged file disappears only after its replacement succeeds.
            [ -e "$staged/new-$name" ] && continue
            if [ -e "$staged/old-$name" ]; then
                mv -fT -- "$staged/old-$name" "$config_dir/$name" || restore_failed=true
            else
                rm -f -- "$config_dir/$name" || restore_failed=true
            fi
        done
        if [ "$restore_failed" = true ]; then
            echo "sunshine-$device: could not restore configuration, recovery files are in $staged" >&2
            return "$status"
        fi
    fi
    rm -rf -- "$staged"
    return "$status"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for name in "${updates[@]}"; do
    target="$config_dir/$name"
    case "$name" in sunshine.conf) desired=$desired_conf ;; apps.json) desired=$desired_apps ;; esac
    if [ -e "$target" ]; then
        ln -- "$target" "$staged/old-$name"
    fi
    install -m 600 -- "$desired" "$staged/new-$name"
done
replacing=true
for name in "${updates[@]}"; do
    mv -fT -- "$staged/new-$name" "$config_dir/$name"
done
replacing=false
