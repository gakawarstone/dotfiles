#!/usr/bin/env bash

set -euo pipefail

if [[ $# == 0 ]]; then
    user_dir=$HOME
    config_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
elif [[ $# == 2 && $1 == --home-manager ]]; then
    user_dir=$2
    config_dir="$user_dir/dotfiles/configs/zen"
else
    printf 'Usage: %s [--home-manager HOME_DIRECTORY]\n' "$0" >&2
    exit 2
fi
user_dir=$(CDPATH= cd -- "$user_dir" && pwd -P)

if [[ -f "$user_dir/.zen/profiles.ini" ]]; then
    zen_root="$user_dir/.zen"
elif [[ -f "$user_dir/.var/app/app.zen_browser.zen/.zen/profiles.ini" ]]; then
    zen_root="$user_dir/.var/app/app.zen_browser.zen/.zen"
else
    if [[ $# == 2 ]]; then
        echo 'Zen has no profile yet. Run Zen once and reapply Home Manager to link its settings.'
        exit 0
    fi
    echo 'Could not find a Zen profiles.ini file' >&2
    exit 1
fi

profile_path=$(
    awk '
        function save_default() {
            if (in_profile && is_default && path != "") profiles[path] = 1
        }
        { sub(/\r$/, "") }
        /^\[/ {
            save_default()
            in_install = /^\[Install[^]]*\]$/
            in_profile = /^\[Profile[0-9]+\]$/
            path = ""
            is_default = 0
        }
        in_install && /^Default=./ { installs[substr($0, 9)] = 1 }
        in_profile && /^Path=/ { path = substr($0, 6) }
        in_profile && /^Default=1$/ { is_default = 1 }
        END {
            save_default()
            for (entry in installs) { default_path = entry; ++count }
            if (!count) {
                for (entry in profiles) { default_path = entry; ++count }
            }
            if (count == 1) print default_path
        }
    ' "$zen_root/profiles.ini"
)

if [[ -z "$profile_path" ]]; then
    echo 'Could not determine a single default Zen profile' >&2
    exit 1
fi

profile_dir="$zen_root/$profile_path"
chrome_dir="$profile_dir/chrome"
if [[ ! -d "$profile_dir" || $(realpath -e -- "$profile_dir") != "$profile_dir" ]]; then
    printf 'Expected an existing Zen profile directory under %s\n' "$zen_root" >&2
    exit 1
fi
if [[ -L "$chrome_dir" || ( -e "$chrome_dir" && ! -d "$chrome_dir" ) ]]; then
    printf 'Refusing to use non-directory or linked chrome path: %s\n' "$chrome_dir" >&2
    exit 1
fi

pending=()
for relative in user.js chrome/userChrome.css; do
    source="$config_dir/${relative##*/}"
    target="$profile_dir/$relative"
    if [[ ! -f "$source" ]]; then
        printf 'Zen configuration source is missing: %s\n' "$source" >&2
        exit 1
    fi
    if [[ -L "$target" && $(realpath -e -- "$target") == "$(realpath -e -- "$source")" ]]; then
        continue
    fi
    if [[ -e "$target" || -L "$target" ]]; then
        printf 'Refusing to replace existing Zen file: %s\n' "$target" >&2
        exit 1
    fi
    pending+=("$relative")
done

if (( ${#pending[@]} )); then
    mkdir -p -- "$chrome_dir"
    for relative in "${pending[@]}"; do
        ln -sT -- "$config_dir/${relative##*/}" "$profile_dir/$relative"
        printf 'Linked %s\n' "$profile_dir/$relative"
    done
    echo 'Restart Zen to apply the configuration'
fi
