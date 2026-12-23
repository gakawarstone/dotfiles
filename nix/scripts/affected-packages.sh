#!/usr/bin/env bash
# Prints the local packages whose derivation differs between a base commit and
# the working tree, as a JSON array of { package, drv } objects.
#
# Comparing derivations instead of file names catches every cause: a recipe, a
# patch, the overlay, a shared helper or an input in flake.lock.
set -euo pipefail

base=${1:?usage: affected-packages.sh <base-commit>}
root=$(git rev-parse --show-toplevel)
base=$(git -C "$root" rev-parse --verify "$base^{commit}")

derivations() {
  # home-manager and nixos-rebuild are upstream packages re-exported by flake.nix.
  nix eval --json --no-update-lock-file "$1#packages.x86_64-linux" --apply '
    packages: builtins.mapAttrs (_: package: package.drvPath)
      (removeAttrs packages [ "home-manager" "nixos-rebuild" ])'
}

head_drvs=$(derivations "git+file://$root")
if ! base_drvs=$(derivations "git+file://$root?rev=$base"); then
  echo "Cannot evaluate $base, so every package counts as affected." >&2
  base_drvs='{}'
fi

jq --compact-output --null-input \
  --argjson base "$base_drvs" --argjson head "$head_drvs" '
  [ $head | to_entries[] | select(.value != $base[.key])
    | { package: .key, drv: (.value | ltrimstr("/nix/store/")) } ]'
