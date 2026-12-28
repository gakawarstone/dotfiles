#!/usr/bin/env bash
# Lets Android in Waydroid reach the internet while Docker is running. Docker
# drops forwarded traffic it does not know and forgets added rules on a restart.
# This keeps a running Docker and its containers untouched.
set -euo pipefail

(( EUID == 0 )) || { printf 'Run as root to change the Docker service.\n' >&2; exit 1; }

# The rule inserted last is checked first: allow outgoing connections and their
# replies, drop everything else sent to Android.
rules=(
    '-o waydroid0 -j DROP'
    '-o waydroid0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT'
    '-i waydroid0 -j ACCEPT'
)

target=/etc/systemd/system/docker.service.d/waydroid.conf
install -d "${target%/*}"
{
    printf '# Installed by scripts/install_waydroid_docker.sh in ~/dotfiles.\n[Service]\n'
    for rule in "${rules[@]}"; do
        # The minus keeps Docker running if a command fails, such as the first -D.
        printf 'ExecStartPost=-/usr/bin/iptables -w -D DOCKER-USER %s\n' "$rule"
        printf 'ExecStartPost=-/usr/bin/iptables -w -I DOCKER-USER %s\n' "$rule"
    done
} > "$target"
systemctl daemon-reload

if systemctl is-active --quiet docker.service; then
    for rule in "${rules[@]}"; do
        read -r -a args <<< "$rule"
        iptables -w -D DOCKER-USER "${args[@]}" 2> /dev/null || true
        iptables -w -I DOCKER-USER "${args[@]}"
    done
fi
printf 'Waydroid can reach the internet next to Docker.\n'
