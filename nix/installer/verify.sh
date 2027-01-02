set -euo pipefail
[[ $EUID == 0 && -f /etc/dotfiles/full-disk && -d /sys/firmware/efi/efivars ]]
for spec in "${volumes[@]}"; do
    [[ $(findmnt -nro FSROOT -M "${spec#*:}") == "/${spec%:*}" ]]
    [[ $(findmnt -nro SOURCE -M "${spec#*:}") == /dev/mapper/cryptroot* ]]
done
[[ $(findmnt -nro SOURCE -M /boot) -ef $disk-part1 ]]
cryptsetup status cryptroot | grep -F "$(realpath "$disk-part2")"
swapon --show=NAME --noheadings | grep -Fx /swap/swapfile
echo "Btrfs resume offset (pages):"
btrfs inspect-internal map-swapfile -r /swap/swapfile
systemctl is-active home-snapshots.timer
if [[ -b $disk-part3 ]]; then
    for file in /boot/loader/entries/rollback.conf /boot/EFI/rollback/{linux,initrd}; do test -s "$file"; done
    echo "After testing login, secrets, Docker, network, snapshots, hibernation, rebuild and rollback, type VERIFIED"
    read -r answer
    [[ $answer == VERIFIED ]]
    touch /var/lib/full-disk-verified
fi
