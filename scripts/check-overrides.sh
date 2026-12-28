#!/usr/bin/env bash
# Finds what bypasses this repository in the home directory: broken links into the
# checkout, links into other worktrees, and programs in ~/.local/bin that hide the
# version from Nix. It only reports and exits with 1 if it finds something.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# Git lists the main checkout first, also when this runs in another worktree.
mapfile -t worktrees < <(git -C "$repo_dir" worktree list --porcelain | sed -n 's/^worktree //p')
checkout=${worktrees[0]}
nix_bins=("$HOME/.nix-profile/bin" "/etc/profiles/per-user/${USER:-$(id -un)}/bin" /run/current-system/sw/bin)
found=0

report() {
    printf '%-9s %s -> %s\n' "$1" "$2" "$3"
    found=1
}

in_other_worktree() {
    local worktree
    # T3 Code keeps its worktrees here. The link may outlive the worktree.
    [[ $1 != "$HOME/.t3/worktrees/"* ]] || return 0
    for worktree in "${worktrees[@]:1}"; do
        [[ $1 != "$worktree" && $1 != "$worktree"/* ]] || return 0
    done
    return 1
}

# Backups keep old links on purpose.
mapfile -d '' links < <(find "$HOME" -maxdepth 6 \( \
    -path "$HOME/.cache" -o -path "$HOME/.t3" -o -path "$checkout" -o -name node_modules \
    -o -path "$HOME/.local/state/dotfiles-backups" -o -path "$HOME/.local/state/dotfiles/backups" \
    \) -prune -o -type l -print0 2> /dev/null | sort --zero-terminated)
targets=()
if (( ${#links[@]} )); then
    mapfile -d '' targets < <(printf '%s\0' "${links[@]}" | xargs --null readlink --canonicalize-missing --zero --)
    # A link that disappears during the scan would shift the pairs below.
    (( ${#links[@]} == ${#targets[@]} )) || { echo "Links changed during the scan. Run it again." >&2; exit 2; }
fi

for index in "${!links[@]}"; do
    link=${links[index]}
    target=${targets[index]}
    if in_other_worktree "$target"; then
        report worktree "$link" "$target"
    elif [[ $target == "$checkout"/* && ! -e $target ]]; then
        report broken "$link" "$target"
    fi
done

for program in "$HOME"/.local/bin/*; do
    case ${program##*/} in Telegram|telegram-desktop) continue ;; esac
    [[ -f $program && -x $program && $(readlink -f -- "$program") != /nix/store/* ]] || continue
    for bin in "${nix_bins[@]}"; do
        if [[ -x $bin/${program##*/} ]]; then
            report hides "$program" "$bin/${program##*/}"
            break
        fi
    done
done

python3 "$repo_dir/scripts/check-telegram.py" || found=1

(( found )) || echo "Nothing bypasses the repository."
exit "$found"
