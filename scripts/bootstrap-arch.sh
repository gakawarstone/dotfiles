#!/usr/bin/env bash
# Sets up a clean Arch Linux for the gws@arch profile. Called by make bootstrap
# with the required packages as arguments. Every step looks at the current state
# first, so running it again only does what is missing.
#
#   INSTALLERS="name ..."  also run these optional installers, see the table below
#   YES=1                  answer pacman's questions
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
configuration=gws@arch
cd -- "$repo_dir"

step() { printf '\n==> %s\n' "$*"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }

# Parts of the session that depend on the system's GPU driver, portals or
# libraries. Home Manager installs the rest, such as Foot and Grim.
desktop_packages=(
    hyprland hyprpaper quickshell qt6-5compat wofi gvfs brightnessctl
    xdg-desktop-portal-hyprland
)

# Optional installers in the order they run. Each needs sudo, a device or a
# manual step, so none of them runs unless it is named.
installers=(system desktop orbit thunderbird-policy zen-policy ps5-pro ps5-framegen ps5-games ipad-screen energy-meter split-dns)
declare -A about=(
    [system]="All pacman packages of the work PC, with the NVIDIA driver (sudo)"
    [desktop]="Hyprland, Quickshell and other parts of the session (sudo)"
    [orbit]="SDDM login screen, enabled at boot (sudo, after desktop)"
    [thunderbird-policy]="Catppuccin theme for Thunderbird (sudo)"
    [zen-policy]="Extensions and settings for Zen (sudo)"
    [ps5-pro]="Chiaki-ng from Flatpak, then pair the PS5 (sudo for ddcutil)"
    [ps5-framegen]="Chiaki-ng with frame generation, built from source"
    [ps5-games]="PS5 game shortcuts, need ps5-framegen (sudo for ImageMagick)"
    [ipad-screen]="iPad as a screen, then pair it, inside Hyprland (sudo)"
    [energy-meter]="Access to the CPU energy counter for Energy Meter (sudo)"
    [split-dns]="Only university names use the DNS servers of the HSFL VPN (sudo)"
)

is_installed() {
    case $1 in
        system) bash scripts/arch-packages.sh list | xargs pacman -T > /dev/null ;;
        desktop) pacman -T "${desktop_packages[@]}" > /dev/null ;;
        orbit) [[ -e /etc/sddm.conf.d/90-orbit.conf ]] ;;
        thunderbird-policy) [[ -e /etc/thunderbird/policies/policies.json ]] ;;
        zen-policy) [[ -e /etc/zen/policies/policies.json ]] ;;
        ps5-pro) flatpak info --user io.github.streetpea.Chiaki4deck &> /dev/null && pacman -Q ddcutil &> /dev/null ;;
        ps5-framegen) [[ -x $HOME/.local/opt/chiaki-ng-framegen/chiaki ]] ;;
        ps5-games) [[ -e $HOME/.local/bin/ps5-game ]] ;;
        ipad-screen) [[ -e $HOME/.config/sunshine-ipad/sunshine_state.json ]] ;;
        energy-meter) [[ -e /etc/udev/rules.d/99-omarchy-energy-rapl.rules ]] ;;
        split-dns) [[ $(readlink -f /etc/resolv.conf) == /run/systemd/resolve/stub-resolv.conf ]] ;;
    esac
}

# Runs with set -e disabled, so chain dependent commands with &&.
run_installer() {
    case $1 in
        system) install_system ;;
        desktop) install_packages "${desktop_packages[@]}" ;;
        orbit) sudo bash scripts/install-orbit.sh ;;
        thunderbird-policy)
            sudo bash scripts/install_thunderbird_policy.sh \
                "$HOME/.local/share/thunderbird-dotfiles/policies.json"
            ;;
        zen-policy)
            sudo bash scripts/install_zen_policy.sh "$HOME/.local/share/zen-dotfiles/policies.json"
            ;;
        ps5-pro)
            # ddcutil switches the monitor to the console for PS5 PRO HDMI.
            install_packages ddcutil && bash scripts/install_ps5_pro.sh
            ;;
        ps5-framegen) bash scripts/install_ps5_pro_framegen.sh ;;
        ps5-games)
            install_packages imagemagick libsecret &&
                bash scripts/install_ps5_game_shortcuts.sh
            ;;
        ipad-screen) bash scripts/install_ipad_screen.sh ;;
        energy-meter) bash packages/energy-meter/install.sh ;;
        split-dns) sudo bash scripts/install_split_dns.sh ;;
    esac
}

# The list describes the work PC. It does not set up the bootloader or services.
install_system() {
    local packages
    # Steam and the 32-bit libraries come from multilib, which Arch disables.
    if ! pacman-conf --repo-list | grep -qx multilib; then
        printf 'Enable the multilib repository in /etc/pacman.conf first.\n' >&2
        return 1
    fi
    mapfile -t packages < <(bash scripts/arch-packages.sh list)
    # Without the explicit mark, removing another package could take these along.
    install_packages "${packages[@]}" &&
        sudo pacman -D --asexplicit "${packages[@]}" > /dev/null &&
        printf 'Install these from the AUR with yay: %s\n' "$(bash scripts/arch-packages.sh aur | xargs)"
}

install_packages() {
    local missing options=()
    # pacman -T prints the packages that are not installed.
    mapfile -t missing < <(pacman -T "$@")
    if (( ${#missing[@]} == 0 )); then
        printf 'Already installed.\n'
        return
    fi
    [[ -z ${YES:-} ]] || options=(--noconfirm)
    # Arch does not support installing against a refreshed database without
    # upgrading, so this is a full upgrade, and only when something is missing.
    sudo pacman -Syu --needed "${options[@]}" "${missing[@]}"
}

(( EUID != 0 )) || fail "Run as your desktop user, without sudo."
[[ $(bash scripts/detect-configuration.sh) == "$configuration" ]] || fail "This setup is only for Arch Linux."
[[ $(uname -m) == x86_64 ]] || fail "This setup requires x86_64."
[[ $(id -un) == gws && $HOME == /home/gws ]] || fail "The profile is written for the user gws with the home directory /home/gws."
[[ $(readlink -f -- "$HOME/dotfiles") == "$repo_dir" ]] ||
    fail "The profile links to files in ~/dotfiles. Clone this repository there and run make bootstrap from it."
# The profile manages user services and refuses to guess their state.
systemctl --user show-environment &> /dev/null ||
    fail "There is no systemd user session. Log in as gws directly instead of using su or sudo."

read -r -a selected <<< "${INSTALLERS:-}"
for name in "${selected[@]}"; do
    [[ -v about[$name] ]] || fail "Unknown installer: $name. Available: ${installers[*]}"
done

step "Arch packages"
packages=(base-devel git "$@")
PATH=$PATH:/nix/var/nix/profiles/default/bin
# Keep a Nix that was installed in another way.
command -v nix > /dev/null || packages+=(nix)
install_packages "${packages[@]}"

step "Swaylock PAM policy"
if ! cmp -s configs/swaylock/arch.pam /etc/pam.d/swaylock; then
    sudo bash scripts/install-swaylock-pam.sh
fi

step "Nix"
if pacman -Q nix &> /dev/null &&
    ! systemctl is-enabled --quiet nix-daemon.service &&
    ! systemctl is-enabled --quiet nix-daemon.socket; then
    sudo systemctl enable --now nix-daemon.service
fi
# The Arch package leaves /nix/store to the daemon, which creates it on the first
# connection. Without this, the first build of an ordinary user fails.
for attempt in {1..10}; do
    nix --extra-experimental-features nix-command store info && break
    (( attempt < 10 )) || fail "Nix does not respond. Check systemctl status nix-daemon.service."
    sleep 1
done

features=$(nix config show experimental-features 2> /dev/null || true)
if [[ " $features " == *' nix-command '* && " $features " == *' flakes '* ]]; then
    printf 'Flakes are already enabled.\n'
else
    sudo mkdir -p /etc/nix
    printf '\n# Added by make bootstrap in ~/dotfiles.\nextra-experimental-features = nix-command flakes\n' |
        sudo tee -a /etc/nix/nix.conf > /dev/null
    printf 'Enabled flakes in /etc/nix/nix.conf.\n'
fi

step "Home Manager profile"
bash scripts/generation.sh switch "$configuration" || fail "
The profile was not applied. If a file is in the way, it was left untouched:
move it aside or merge it into the repository, then run make bootstrap again."

failed=()
for name in "${installers[@]}"; do
    [[ " ${selected[*]} " == *" $name "* ]] || continue
    step "Installer: $name"
    run_installer "$name" || failed+=("$name")
done

step "Optional installers"
printf 'Run them with make bootstrap INSTALLERS="name ...".\n'
for name in "${installers[@]}"; do
    mark=' '
    ! is_installed "$name" || mark=x
    printf '  [%s] %-19s %s\n' "$mark" "$name" "${about[$name]}"
done

step "Left to do by hand"
if [[ ! -r $HOME/.config/sops/age/keys.txt ]]; then
    printf '%s\n' '- The SOPS key ~/.config/sops/age/keys.txt is missing. The profile works without it,' \
        '  but WakaTime, tgsend and GitLab have no credentials and Git has no identity.' \
        '  Restore the key from your backup with mode 600 and run make switch. See' \
        '  nix/docs/sops.md.'
fi
if [[ $(getent passwd gws) != */fish ]]; then
    printf '%s\n' '- Make fish the login shell: sudo pacman -S --needed fish && chsh -s /usr/bin/fish'
fi
printf '%s\n' '- Install Zen, Thunderbird and other desktop apps, see readme.md.' \
    '- Download the local language models with make models if you want them.' \
    '- Log in again so that the session finds the Nix profile.'

(( ${#failed[@]} == 0 )) || fail "
These installers failed: ${failed[*]}"
