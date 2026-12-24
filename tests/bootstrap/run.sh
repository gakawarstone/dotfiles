#!/usr/bin/env bash
# Runs make bootstrap, switch and rollback in a fresh Arch Linux container.
# Needs rootless Podman, which can run systemd inside. Tests the working tree,
# including uncommitted files, and removes the container afterwards.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
image=docker.io/library/archlinux:latest
container=dotfiles-bootstrap-$$

had_image=
! podman image exists "$image" || had_image=1
cleanup() {
    podman rm --force --time 0 "$container" > /dev/null 2>&1 || true
    [[ -n $had_image ]] || podman rmi "$image" > /dev/null 2>&1 || true
}
trap cleanup EXIT

podman pull --quiet "$image" > /dev/null
# The extra permissions are for the Nix build sandbox. They apply only inside
# the user namespace of the rootless container.
podman run --detach --name "$container" --systemd=always \
    --cap-add SYS_ADMIN --security-opt unmask=ALL --security-opt seccomp=unconfined \
    "$image" /usr/lib/systemd/systemd > /dev/null
for _ in {1..30}; do
    state=$(podman exec "$container" systemctl is-system-running 2> /dev/null || true)
    [[ $state != running && $state != degraded ]] || break
    sleep 1
done

# What readme.md expects from the person: a user with sudo, git and make.
podman exec "$container" bash -euc '
    pacman -Syu --noconfirm --needed git make sudo > /dev/null 2>&1
    useradd --create-home gws
    echo "gws ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/gws
    # Starts the systemd user session that a real login has.
    loginctl enable-linger gws
'
git ls-files -z --cached --others --exclude-standard |
    tar --create --null --files-from=- --ignore-failed-read |
    podman exec --interactive --user gws "$container" \
        bash -c 'mkdir ~/dotfiles && tar --extract --directory ~/dotfiles'
podman exec "$container" su - gws -c 'bash dotfiles/tests/bootstrap/inside.sh'
