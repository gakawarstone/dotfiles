#!/usr/bin/env bash
# Prints the packages from cached-packages.json that the Cachix cache lacks, in
# the format of affected-packages.sh.
#
# Run on master, this fills a new cache and restores what Cachix has expired.
set -euo pipefail

cache=${1:?usage: uncached-packages.sh <cachix-cache>}
root=$(git rev-parse --show-toplevel)

packages=$(nix eval --json --no-update-lock-file "git+file://$root#packages.x86_64-linux" --apply "
  packages: map (name: {
    package = name;
    drv = baseNameOf packages.\${name}.drvPath;
    out = baseNameOf packages.\${name}.outPath;
  }) (builtins.fromJSON (builtins.readFile $root/nix/scripts/cached-packages.json))" --impure)

missing=()
while IFS=$'\t' read -r package out; do
  status=$(curl --silent --show-error --retry 3 --max-time 30 --output /dev/null \
    --write-out '%{http_code}' "https://$cache.cachix.org/${out%%-*}.narinfo")
  case $status in
    200) ;;
    404) missing+=("$package") ;;
    *) echo "Cannot look up $package in $cache.cachix.org: HTTP $status." >&2; exit 1 ;;
  esac
done < <(jq --raw-output '.[] | [.package, .out] | @tsv' <<< "$packages")

jq --compact-output '
  map(select(.package | IN($ARGS.positional[])) | { package, drv, cache: true })' \
  <<< "$packages" --args "${missing[@]}"
