#!/usr/bin/env bash
# Arch Linux. The greeter runs outside Home Manager, before anyone logs in.
set -euo pipefail
cd "$(dirname "$0")/.."
theme=/usr/share/sddm/themes/orbit
if [[ -L /etc/systemd/system/display-manager.service &&
      $(readlink -f /etc/systemd/system/display-manager.service) != /usr/lib/systemd/system/sddm.service ]]; then
    echo "Another display manager is enabled." >&2
    exit 1
fi
test -r /usr/share/wayland-sessions/hyprland.desktop
pacman -S --needed --noconfirm sddm xorg-xrandr adwaita-icon-theme qt6-svg imagemagick
install -Dm644 -t "$theme" configs/sddm/orbit/{Main.qml,OrbitSky.qml,metadata.desktop}
# The emblem is centered in the existing 3840x2160 wallpaper.
magick wallpapers/flatppuccin_4k_macchiato.png -crop 720x720+1560+720 +repage \
    -fuzz 4% -transparent '#24273a' "$theme/cat.png"
chmod 644 "$theme/cat.png"
install -Dm755 configs/sddm/orbit-setup /etc/sddm/orbit-setup
install -Dm644 configs/sddm/orbit.conf /etc/sddm.conf.d/90-orbit.conf
# Starting SDDM immediately would end the current tty1 session.
systemctl enable sddm.service
