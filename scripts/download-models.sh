#!/usr/bin/env bash
# Downloads the missing files of the local models and verifies all of them.
# Usage: download-models.sh [manifest.json]. The default manifest is models.nix.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
dir="$HOME/.local/share/llama/models"
# Do not fill the system disk to the last byte.
reserve=$((5 * 1024 ** 3))

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

size_of() {
    if [[ -e $1 ]]; then stat -Lc %s -- "$1"; else echo 0; fi
}

matches() { # path size sha256
    [[ $(size_of "$1") == "$2" ]] && sha256sum --status -c - <<<"$3  $1"
}

fetch() { # url path size
    local attempt status
    for attempt in 1 2 3 4 5; do
        # A finished file would make the server reject the range.
        [[ $(size_of "$2") == "$3" ]] && return 0
        status=0
        curl -fL --continue-at - --connect-timeout 30 --speed-limit 1024 --speed-time 60 \
            --output "$2" -- "$1" || status=$?
        [[ $status == 0 ]] && return 0
        # 22 is an HTTP error such as 404: the partial file stays for the next run.
        [[ $status == 22 || $attempt == 5 ]] && return "$status"
        printf 'Connection lost, resuming (%s of 5)\n' "$((attempt + 1))" >&2
        sleep "$attempt"
    done
}

if [[ $# -gt 0 ]]; then
    manifest=$(<"$1")
else
    manifest=$(nix --extra-experimental-features nix-command eval --json \
        --file "$repo/nix/home/gws/apps/local-models/models.nix")
fi
files=$(jq -er '.[] | .model, .mmproj // empty | [.name, .size, .sha256, .url] | @tsv' <<<"$manifest") ||
    fail 'The model list is empty or invalid.'

declare -A seen=()
while IFS=$'\t' read -r name _; do
    [[ -z ${seen[$name]+x} ]] || fail "Duplicate filename: $name"
    seen[$name]=1
done <<<"$files"

mkdir -p -- "$dir"
exec 9<"$dir"
flock -n 9 || fail 'Another download is already running.'

# Hash the files that are already here at the same time: each takes a while.
declare -A checks=()
needed=0
while IFS=$'\t' read -r name size sha256 url; do
    if [[ -e $dir/$name ]]; then
        printf 'Verifying %s\n' "$name"
        matches "$dir/$name" "$size" "$sha256" &
        checks[$name]=$!
    else
        part="$dir/$name.part"
        if (($(size_of "$part") > size)); then
            rm -- "$part"
        fi
        needed=$((needed + size - $(size_of "$part")))
    fi
done <<<"$files"

broken=0
for name in "${!checks[@]}"; do
    if wait "${checks[$name]}"; then
        printf 'OK %s\n' "$name"
    else
        printf 'Checksum mismatch: %s\nMove it away and run make models again.\n' "$dir/$name" >&2
        broken=1
    fi
done

if ((needed > 0)); then
    available=$(df --output=avail -B1 -- "$dir" | tail -n 1)
    ((available >= needed + reserve)) ||
        fail "Not enough space in $dir: $((needed / 1000 ** 3)) GB to download plus a 5 GB reserve, $((available / 1000 ** 3)) GB free."
fi

while IFS=$'\t' read -r name size sha256 url; do
    [[ -e $dir/$name ]] && continue
    part="$dir/$name.part"
    printf 'Downloading %s\n' "$name"
    fetch "$url" "$part" "$size" || fail "Download failed: $url. Run make models again to resume."
    if ! matches "$part" "$size" "$sha256"; then
        rm -- "$part"
        fail "Checksum mismatch: $url. The download was deleted."
    fi
    mv -- "$part" "$dir/$name"
    printf 'OK %s\n' "$name"
done <<<"$files"
exit "$broken"
