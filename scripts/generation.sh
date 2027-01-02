#!/usr/bin/env bash
# Builds, applies, cleans or rolls back one configuration. Called by nix/Makefile.
# A name with @ is a standalone Home Manager profile, any other a NixOS host.
set -euo pipefail

usage() {
    printf 'Usage: %s {build|switch|rollback|clean} CONFIGURATION [nix build options]\n' "$0" >&2
    exit 2
}
fail() { printf '%s\n' "$*" >&2; exit 1; }

(( $# >= 2 )) || usage
action=$1
configuration=$2
shift 2
case $action in build|switch|rollback|clean) ;; *) usage ;; esac
root=${DOTFILES_TEST_ROOT:-}
# The same cache as in nix/modules/system/base.nix.
cache_url=https://gakawarstone.cachix.org
cache_key=gakawarstone.cachix.org-1:/7OF/5iTdONA4XPxuCK3jgPORZ6gqVhorrIMn4btW84=
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

if [[ $configuration == *@* ]]; then
    kind=home
    attribute=".#homeConfigurations.\"$configuration\".activationPackage"
    # The same choice of directory as in Home Manager's activation script.
    profile=${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles
    [[ -d $profile ]] || profile=$root/nix/var/nix/profiles/per-user/$(id -un)
    profile+=/home-manager
    current=$profile
else
    kind=nixos
    attribute=".#nixosConfigurations.$configuration.config.system.build.toplevel"
    profile=$root/nix/var/nix/profiles/system
    current=$root/run/current-system
fi

check_machine() {
    if [[ $kind == nixos ]]; then
        [[ -e $root/etc/NIXOS ]] ||
            fail "$configuration is a NixOS host, and this machine does not run NixOS. Use 'make build' to only build it."
    else
        [[ ! -e $root/etc/NIXOS ]] ||
            fail "$configuration is a standalone Home Manager profile. On NixOS, the host configuration includes Home Manager."
        (( EUID != 0 )) || fail "Run as your own user, without sudo."
    fi
}

show_changes() {
    local old=$1 new=$2
    if [[ ! -e $old ]]; then
        printf 'First generation: every package is new.\n'
    elif [[ $(readlink -f -- "$old") == "$(readlink -f -- "$new")" ]]; then
        printf 'No changes.\n'
    else
        nix run --no-update-lock-file --inputs-from . nixpkgs#nvd -- diff "$old" "$new" ||
            nix store diff-closures "$old" "$new"
    fi
}

# The generation that nix-env --rollback selects: the newest one before the current.
find_generations() {
    local name=${profile##*/} target link number
    previous=
    generations=()
    [[ -e $profile || -L $profile ]] || return 0
    target=$(readlink -- "$profile") || fail "Cannot read profile $profile."
    target=${target#"${profile%/*}/"}
    [[ -e $profile && $target =~ ^$name-([1-9][0-9]*)-link$ ]] ||
        fail "Invalid generation link for $profile."
    active=${BASH_REMATCH[1]}
    for link in "$profile"-*-link; do
        number=${link#"$profile-"}
        number=${number%-link}
        [[ -L $link && $number =~ ^[1-9][0-9]*$ ]] || continue
        generations+=("$number")
        if (( number < active && number > ${previous:-0} )); then
            previous=$number
        fi
    done
}

clean_generations() {
    local number
    local -a remove=() run=()
    find_generations
    for number in "${generations[@]}"; do
        [[ $number == "$active" || $number == "$previous" ]] || remove+=("$number")
    done
    [[ $kind == nixos ]] && run=(sudo)
    if (( ${#remove[@]} )); then
        "${run[@]}" nix-env --profile "$profile" --delete-generations "${remove[@]}"
    fi
    # Home Manager installs its packages into the user's Nix profile next to its own.
    # Old generations there keep old packages. A rollback installs its own again.
    if [[ $kind != nixos && -L ${profile%/*}/profile ]]; then
        nix-env --profile "${profile%/*}/profile" --delete-generations old
    fi
}

panel_runs() { qs list --json | grep -q '"pid"'; }

reload_quickshell() {
    [[ -n ${WAYLAND_DISPLAY:-} ]] && panel_runs || return 0
    qs kill
    # With --no-duplicate, a new panel exits if the old one is still stopping.
    for _ in {1..50}; do
        if ! panel_runs; then
            # A daemon still belongs to the calling terminal or agent's systemd scope.
            # The user manager has no XDG_SESSION_TYPE, and without it Chromium uses XWayland.
            systemd-run --user --collect --service-type=exec --property=Restart=on-failure \
                --setenv=XDG_SESSION_TYPE=wayland "$(command -v qs)" --no-duplicate
            return
        fi
        sleep 0.1
    done
    fail 'The configuration is active, but the old panel did not stop. Restart it with: qs kill; qs -d'
}

# Home Manager would list every link it creates, so keep only the outcome of its
# checks for files that are in the way.
rehearse_home() {
    local output
    output=$("$new/activate" 2>&1) || fail "$output"
    printf 'No existing files are in the way.\n'
}

if [[ $action == build ]]; then
    exec nix build --no-update-lock-file "$attribute" "$@"
fi

finish_dry_run() {
    [[ $kind != home ]] || rehearse_home
    printf 'Dry run: nothing was applied.\n'
    exit 0
}

check_machine
if [[ $action == switch ]]; then
    if [[ -f $root/etc/dotfiles/full-disk ]]; then
        [[ $configuration == gklaptop-full-disk ]] || fail "Use gklaptop-full-disk on the encrypted root."
    elif [[ $configuration == gklaptop-full-disk ]]; then
        fail "Install the encrypted root from the migration ISO first."
    fi
fi
if [[ $action == clean ]]; then
    clean_generations
    exit 0
fi
# Home Manager treats even an empty DRY_RUN as a dry run.
[[ -n ${DRY_RUN:-} ]] || unset DRY_RUN

if [[ $action == switch ]]; then
    work_dir=$(mktemp -d)
    trap 'rm -rf -- "$work_dir"' EXIT
    # The link keeps the result from being garbage collected before activation.
    build=(nix build --no-update-lock-file --out-link "$work_dir/generation" "$attribute" "$@")
    # Until a generation with the binary cache is active, only root may add it.
    substituters=$(nix config show substituters)
    if [[ $kind == nixos && $substituters != *"$cache_url"* ]]; then
        printf 'This system does not use %s yet. Building with sudo to download from it.\n' "$cache_url"
        build=(sudo "${build[@]}" --option extra-substituters "$cache_url"
            --option extra-trusted-public-keys "$cache_key")
    fi
    "${build[@]}"
    new=$(readlink -f -- "$work_dir/generation")
    show_changes "$current" "$new"
    [[ ! -v DRY_RUN ]] || finish_dry_run
    if [[ $kind == home ]]; then
        # Checks for conflicting files first, and only then adds the generation.
        "$new/activate"
    else
        sudo nixos-rebuild switch --flake ".#$configuration" "$@"
        reload_quickshell
    fi
else
    find_generations
    number=$previous
    [[ -n $number ]] || fail "There is no earlier generation of $profile to return to."
    new=$(readlink -f -- "$profile-$number-link")
    if [[ -f $root/etc/dotfiles/full-disk && ! -f $new/etc/dotfiles/full-disk ]]; then
        fail "Use the EFI rollback entry to return to the previous disk layout."
    fi
    printf 'Returning to generation %s.\n' "$number"
    show_changes "$current" "$new"
    [[ ! -v DRY_RUN ]] || finish_dry_run
    if [[ $kind == home ]]; then
        # Move the profile only after the older generation is active.
        "$new/activate" --driver-version 1
        nix-env --profile "$profile" --switch-generation "$number"
    else
        # Without --no-reexec it evaluates a configuration first, which may be
        # the very thing that is broken.
        sudo nixos-rebuild switch --rollback --no-reexec
        reload_quickshell
    fi
fi
