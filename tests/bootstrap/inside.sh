#!/usr/bin/env bash
# The scenario of run.sh. Runs as gws inside the container.
set -euo pipefail

[[ -e /run/.containerenv ]] || { echo "Run tests/bootstrap/run.sh instead." >&2; exit 1; }
cd ~/dotfiles
log=/tmp/last.log
profile=$HOME/.local/state/nix/profiles/home-manager

begin() { printf '\n### %s\n' "$*"; }
fail() { printf 'FAILED: %s\n' "$*" >&2; exit 1; }
passes() { "$@" 2>&1 | tee "$log" || fail "$*"; }
refuses() { ! "$@" > "$log" 2>&1 || fail "expected an error: $*"; tail -n 5 "$log"; }
logged() { grep -qF -- "$1" "$log" || fail "no '$1' in the output"; }
generation() { readlink "$profile"; }

# Test the real profile without its large packages, as a commit of its own.
sed -i 's|^    ./pc.nix|&\n    ../../../../tests/bootstrap/slim.nix|' nix/home/gws/profiles/arch.nix
grep -q slim.nix nix/home/gws/profiles/arch.nix || fail "slim.nix was not added to the Arch profile"
git init --quiet
git config user.name test
git config user.email test@example.invalid
git add --all
git commit --quiet --message test

begin "Without a user session nothing starts"
refuses make bootstrap YES=1
logged "no systemd user session"
! command -v nix || fail "Nix was installed too early"
export XDG_RUNTIME_DIR=/run/user/$UID

begin "An existing file stops the first run and stays untouched"
mkdir -p ~/.config
echo mine > ~/.config/starship.toml
refuses make bootstrap YES=1
logged "Preserve /home/gws/.config/starship.toml"
[[ $(cat ~/.config/starship.toml) == mine ]] || fail "the existing file changed"
[[ ! -e $profile ]] || fail "a generation was created despite the conflict"
mv ~/.config/starship.toml ~/starship.backup

begin "Rollback without an earlier generation"
refuses make rollback
logged "no earlier generation"

begin "Bootstrap finishes after the file is moved"
passes make bootstrap YES=1
logged "First generation"
logged "SOPS key ~/.config/sops/age/keys.txt is missing"
pacman -Q nix base-devel python-pillow swaylock
cmp configs/swaylock/arch.pam /etc/pam.d/swaylock
systemctl --user is-enabled --quiet sops-nix.service
! systemctl --user is-failed --quiet sops-nix.service || fail "sops-nix fails without a key"
systemctl is-enabled --quiet nix-daemon.service
systemctl is-active --quiet nix-daemon.service
systemctl --user is-active --quiet nix-gc.timer
[[ $(readlink -f ~/.config/starship.toml) == /nix/store/* ]] || fail "starship.toml is not managed"
[[ $(readlink -f ~/.config/hypr/hyprland.lua) == ~/dotfiles/* ]] || fail "Hyprland files are not editable"
[[ $(readlink -f ~/.config/nvim-nix-trial/init.lua) == ~/dotfiles/* ]] || fail "Neovim files are not editable"
[[ $(readlink ~/.local/state/dotfiles-theme/current) == mocha ]] || fail "no default theme"
bash -lc 'command -v starship' | grep -q nix-profile || fail "the login shell does not find the profile"

begin "A second run changes nothing"
before=$(generation; sha256sum /etc/nix/nix.conf /etc/pam.d/swaylock; wc -l < /var/log/pacman.log)
passes make bootstrap YES=1
logged "No changes."
after=$(generation; sha256sum /etc/nix/nix.conf /etc/pam.d/swaylock; wc -l < /var/log/pacman.log)
[[ $before == "$after" ]] || fail "the second run changed: $before -> $after"

begin "Unknown installers are rejected"
refuses make bootstrap INSTALLERS=nothing
logged "Unknown installer: nothing"

begin "Switch shows and applies a new package"
first=$(generation)
sed -i 's|^    pkgs.zoxide|&\n    pkgs.hello|' tests/bootstrap/slim.nix
passes make switch DRY_RUN=1
logged "No existing files are in the way."
logged "nothing was applied"
[[ $(generation) == "$first" ]] || fail "the dry run changed the profile"
passes make switch
grep -q '^\[A.*hello' "$log" || fail "the new package is not shown"
[[ $(generation) != "$first" ]] || fail "no new generation"
[[ -x ~/.nix-profile/bin/hello ]] || fail "hello is not installed"

begin "Rollback returns to the previous generation"
passes make rollback
grep -q '^\[R.*hello' "$log" || fail "the removed package is not shown"
[[ $(generation) == "$first" ]] || fail "still at $(generation)"
[[ ! -e ~/.nix-profile/bin/hello ]] || fail "hello is still installed"
refuses make rollback
logged "no earlier generation"

begin "Build detects the machine as well"
passes make build
[[ -x result/activate ]] || fail "no Home Manager result"

printf '\nAll bootstrap checks passed.\n'
