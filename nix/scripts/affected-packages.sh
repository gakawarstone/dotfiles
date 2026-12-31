#!/usr/bin/env bash
# Prints the local packages whose derivation differs between a base commit and
# the working tree, as a JSON array of { package, drv, cache } objects. `cache`
# marks the packages in cached-packages.json, which CI publishes.
#
# Comparing derivations instead of file names catches every cause: a recipe, a
# patch, the overlay, a shared helper or an input in flake.lock.
set -euo pipefail

base=${1:?usage: affected-packages.sh <base-commit>}
root=$(git rev-parse --show-toplevel)
base=$(git -C "$root" rev-parse --verify "$base^{commit}")

# Packages CI cannot build, with the reason. They are reported, not hidden.
declare -A excluded=(
  [helvetica-255]="font.download answers automated downloads with a browser challenge"
)

derivations() {
  # home-manager and nixos-rebuild are upstream packages re-exported by flake.nix.
  # The private, full workstation ISO is built locally only.
  nix eval --json --no-update-lock-file "$1#packages.x86_64-linux" --apply '
    packages: builtins.mapAttrs (_: package: package.drvPath)
      (removeAttrs packages [ "home-manager" "nixos-rebuild" "gklaptop-iso" "gklaptop-iso-lite" ])'
}

# Evaluate the two independent package sets together. A failed head evaluation
# must still fail CI, while a failed base means we build everything.
head_file=$(mktemp)
trap 'rm -f "$head_file"' EXIT
derivations "git+file://$root" > "$head_file" &
head_pid=$!
if ! base_drvs=$(derivations "git+file://$root?rev=$base"); then
  echo "Cannot evaluate $base, so every package counts as affected." >&2
  base_drvs='{}'
fi
wait "$head_pid"
head_drvs=$(<"$head_file")

affected=$(jq --compact-output --null-input \
  --argjson base "$base_drvs" --argjson head "$head_drvs" \
  --slurpfile cached "$root/nix/scripts/cached-packages.json" '
  [ $head | to_entries[] | select(.value != $base[.key])
    | { package: .key, drv: (.value | ltrimstr("/nix/store/")),
        cache: (.key | IN($cached[0][])) } ]')

for package in "${!excluded[@]}"; do
  if jq --exit-status --arg name "$package" 'any(.package == $name)' <<< "$affected" > /dev/null; then
    echo "::warning::$package changed but is not built: ${excluded[$package]}." >&2
    affected=$(jq --compact-output --arg name "$package" 'map(select(.package != $name))' <<< "$affected")
  fi
done

echo "$affected"
