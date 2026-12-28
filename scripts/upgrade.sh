#!/usr/bin/env bash
# Fast-forwards the checkout to master on GitHub. Called by `make upgrade`, which
# then applies the configuration. Stops instead of overwriting anything.
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }

# Bash reads scripts while running them, and the merge may replace this one.
main() {
    local branch changes target
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

    branch=$(git symbolic-ref --quiet --short HEAD) || fail "No branch is checked out in $PWD. Switch to master first."
    [[ $branch == master ]] || fail "$PWD is on $branch. Switch to master first."
    changes=$(git status --porcelain)
    [[ -z $changes ]] || fail "$PWD has uncommitted changes. Commit or move them first:"$'\n'"$changes"

    git fetch origin master
    target=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
    git merge-base --is-ancestor HEAD "$target" ||
        fail "master in $PWD has commits that are not on GitHub. Push or move them first."
    # Git would otherwise replace ignored files that master now contains.
    git merge --ff-only --no-overwrite-ignore "$target"
}

main "$@"
exit
