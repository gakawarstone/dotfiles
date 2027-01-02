set -euo pipefail
export LC_ALL=C
unset IN_DISKO_TEST
die() { echo "$*" >&2; exit 1; }
[[ $EUID == 0 && -d /sys/firmware/efi/efivars ]] || die "Boot the installer in UEFI mode and run as root."
action=${1:-}
if [[ -z $action ]]; then
    action=$(gum choose preflight backup migrate install recover finalize shell poweroff)
fi
case $action in
    shell) exec bash -l ;;
    poweroff) exec systemctl poweroff ;;
    check-downloads|preflight|backup|migrate|install|recover|finalize) ;;
    *) die "Unknown operation" ;;
esac
p1=$disk-part1 p2=$disk-part2 p3=$disk-part3
crypt=/dev/mapper/cryptroot
work=$(mktemp -d)
old=$work/nixos
arch=$work/arch
esp=$work/efi
mkdir "$old" "$arch" "$esp"
cleanup() {
    local dir
    for dir in "$old" "$arch" "$esp"; do
        if mountpoint -q "$dir"; then umount "$dir"; fi
    done
}
trap cleanup EXIT
uuid() { blkid -p -s UUID -o value "$1"; }
bytes() { blockdev --getsize64 "$1"; }
available() { df -B1 --output=avail "$1" | tail -1; }
idle() {
    [[ -b $disk && $(lsblk -dnro TYPE "$disk") == disk ]] || die "Missing disk $disk"
    [[ ! -e $crypt && -z $(lsblk -nrpo MOUNTPOINTS "$disk" | tr -d '[:space:]') ]] || die "Disk in use"
    [[ -z $(lsblk -nro TYPE "$disk" | grep -Ev '^(disk|part)$' || true) ]] || die "Active device mapping"
    mkdir -p /mnt
    [[ ! -L /mnt && -z $(find /mnt -mindepth 1 -print -quit) ]] || die "/mnt must be empty"
    ! mountpoint -q /mnt || die "/mnt mounted"
    lsblk -o NAME,MODEL,SERIAL,SIZE,FSTYPE,UUID "$disk"
}
confirm() {
    echo "$1"
    echo "Type the exact disk ID: ${disk##*/}"
    read -r answer
    [[ $answer == "${disk##*/}" ]] || die "Cancelled"
    idle
}
layout() {
    sfdisk --json "$disk" | jq -e --argjson count "$1" '
      .partitiontable | .label=="gpt" and (.partitions | length)==$count and
      (.partitions | map(.start) == (map(.start)|sort))' >/dev/null
    for i in $(seq "$1"); do
        [[ $(lsblk -dnro PARTN "$disk-part$i") == "$i" &&
           $(lsblk -dnro PKNAME "$disk-part$i") == "$(basename "$(realpath "$disk")")" ]]
    done
    [[ $1 == 2 ]] || [[ $(uuid "$p1") == 5B61-490E &&
        $(uuid "$p3") == e56dbcb6-86aa-44c6-9adb-fd00eb92ed68 &&
        $(blkid -p -s TYPE -o value "$p3") == ext4 ]]
}
preflight() {
    layout 3
    [[ $(blkid -p -s TYPE -o value "$p2") == ext4 ]]
    for dev in "$p2" "$p3"; do e2fsck -fn "$dev"; done
    mount -o ro,noload "$p2" "$arch"
    mount -o ro,noload "$p3" "$old"
    mount -o ro "$p1" "$esp"
    [[ -f $old/etc/NIXOS && -s $old/etc/ssh/ssh_host_ed25519_key && -d $old/home/gws ]]
    profile=$(readlink "$old/nix/var/nix/profiles/system")
    [[ $profile =~ ^system-([0-9]+)-link$ ]]
    entry=loader/entries/nixos-generation-${BASH_REMATCH[1]}.conf
    [[ -s $esp/$entry && ! -e $esp/loader/entries/rollback.conf && ! -e $esp/EFI/rollback ]]
    for path in swap .snapshots; do
        [[ ! -e $old/$path ]] || die "Review existing /$path before migration"
    done
    grep -Fq "init=$(readlink "$old/nix/var/nix/profiles/$profile")/init" "$esp/$entry"
    (( $(available "$esp") > 256*1024**2 )) || die "Insufficient EFI space"
    # Lite has no local closure to measure. Reserve space for downloads and builds.
    local closure=$((64 * 1024**3))
    if [[ -n $system ]]; then
        closure=$(nix --extra-experimental-features nix-command path-info -S "$system" | awk '{print $2}')
    fi
    [[ $closure =~ ^[0-9]+$ ]]
    (( $(bytes "$p2") > $(bytes "$p3") + $(numfmt --from=iec "$swapSize") + closure + 2*1024**3 )) || die "Insufficient migration space"
    ls -la "$arch"
}
backup() {
    mountpoint -q /backup || die "Mount a separate backup filesystem at /backup"
    [[ -b $(findmnt -no SOURCE -M /backup | cut -d'[' -f1) ]] || die "Backup must be on a block device"
    export RESTIC_REPOSITORY=/backup/gklaptop
    [[ ! -e $RESTIC_REPOSITORY && ! -L $RESTIC_REPOSITORY ]]
    restic init
    cd "$work"
    restic backup --one-file-system arch efi nixos
    restic check --read-data
    restic restore latest --target "$work/probe" --include /nixos/etc/ssh/ssh_host_ed25519_key --include "/efi/$entry"
    for file in nixos/etc/ssh/ssh_host_ed25519_key "efi/$entry"; do cmp "$file" "probe/$file"; done
    echo "$(uuid "$p2") $(uuid "$p3") $(uuid "$p1")" > /run/gklaptop-backup
}
secret() {
    printf '%s: ' "$1" >&2
    IFS= read -rs value
    echo >&2
    [[ -n $value ]] || die "Empty passphrase"
    printf %s "$value"
}
add_key() {
    recovery=$(secret "New independent recovery passphrase")
    [[ $recovery != "$key" && $recovery == "$(secret "Repeat recovery passphrase")" ]]
    printf %s "$key" | cryptsetup luksAddKey --key-file - "$p2" <(printf %s "$recovery")
    printf %s "$recovery" | cryptsetup open --test-passphrase --key-slot 1 "$p2" --key-file -
    unset key recovery
}
mount_volumes() {
    for spec in "${volumes[@]}"; do
        mount -t btrfs --mkdir -o "compress=zstd:3,noatime,nodiscard,subvol=${spec%:*}" "$crypt" "/mnt${spec#*:}"
    done
    mount --mkdir -o umask=0077 "$p1" /mnt/boot
}
check_downloads() {
    [[ -n $flake ]] || return 0
    echo "Lite needs Internet throughout installation. Checking the cache and build plan..."
    curl -fsS --max-time 20 https://cache.nixos.org/nix-cache-info >/dev/null
    nix build --dry-run --no-link --no-update-lock-file "$flake#nixosConfigurations.gklaptop-full-disk.config.system.build.toplevel"
}
install_system() {
    chmod 700 /mnt/.snapshots /mnt/swap
    btrfs inspect-internal map-swapfile -r /mnt/swap/swapfile
    if [[ -n $flake ]]; then
        until nixos-install --flake "$flake#gklaptop-full-disk" --no-root-passwd --no-channel-copy --max-jobs 2 --cores 2; do
            echo "Installation failed. Fix the issue in another console, then type RETRY to retry without formatting." >&2
            read -r answer
            [[ $answer == RETRY ]] || die "Stopped with target mounted at /mnt"
        done
    else
        nixos-install --system "$system" --no-root-passwd --no-channel-copy --substituters ""
    fi
    sync
}
rollback_entry() {
    local boot=/mnt/boot
    mkdir "$boot/EFI/rollback"
    while read -r field path rest; do
        case $field in
            linux|initrd)
                [[ $path == /EFI/nixos/* ]]
                cp "$boot$path" "$boot/EFI/rollback/$field"
                echo "$field /EFI/rollback/$field" ;;
            title) echo "title Rollback NixOS (p3)" ;;
            *) echo "$field $path $rest" ;;
        esac
    done < "$boot/$entry" > "$boot/loader/entries/rollback.conf"
    for field in linux initrd; do test -s "$boot/EFI/rollback/$field"; done
    sync
}
if [[ $action == check-downloads ]]; then
    check_downloads
    exit
fi
idle
case $action in
    preflight) preflight ;;
    backup) preflight; backup ;;
    migrate)
        preflight
        [[ $(cat /run/gklaptop-backup) == "$(uuid "$p2") $(uuid "$p3") $(uuid "$p1")" ]]
        ! mountpoint -q /backup || die "Disconnect the backup first"
        umount "$arch" "$old" "$esp"
        check_downloads
        confirm "Erase p2 (Arch). Preserve p3 and add boot entries to p1."
        layout 3
        mount -o ro,noload "$p3" "$old"
        key=$(secret "New LUKS passphrase")
        [[ $key == "$(secret "Repeat LUKS passphrase")" ]]
        printf %s "$key" | cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$p2"
        printf %s "$key" | cryptsetup open --key-file - "$p2" cryptroot
        add_key
        mkfs.btrfs "$crypt"
        mount -t btrfs "$crypt" /mnt
        for spec in "${volumes[@]}"; do btrfs subvolume create "/mnt/${spec%:*}"; done
        umount /mnt
        mount_volumes
        btrfs filesystem mkswapfile --size "$swapSize" /mnt/swap/swapfile
        rsync -aHAXxS --numeric-ids --exclude=/boot/ --exclude=/swap/ --exclude=/.snapshots/ "$old/" /mnt/
        rollback_entry
        install_system
        date +%s > /mnt/var/lib/full-disk-start
        ;;
    install)
        mountpoint -q /backup || die "Mount the host key backup at /backup"
        [[ -s /backup/ssh_host_ed25519_key && -s /backup/ssh_host_ed25519_key.pub ]]
        ssh-keygen -y -f /backup/ssh_host_ed25519_key | cut -d' ' -f1,2 | cmp - <(cut -d' ' -f1,2 /backup/ssh_host_ed25519_key.pub)
        [[ ! -b $p3 || ! -f /run/gklaptop-backup ]] || die "Use migrate to preserve p3"
        check_downloads
        confirm "DESTROY ALL PARTITIONS including EFI and rollback. Clean install only."
        "$partition"
        key=$(secret "Repeat primary LUKS passphrase")
        printf %s "$key" | cryptsetup open --test-passphrase --key-file - "$p2"
        add_key
        install -Dm600 /backup/ssh_host_ed25519_key -t /mnt/etc/ssh
        install -m644 /backup/ssh_host_ed25519_key.pub /mnt/etc/ssh/
        install_system
        nixos-enter --root /mnt -c 'passwd gws'
        ;;
    recover|finalize)
        count=$(lsblk -nro TYPE "$disk" | grep -cx part)
        [[ $count == 2 || $count == 3 ]]
        layout "$count"
        cryptsetup isLuks --type luks2 "$p2"
        if [[ $action == finalize ]]; then
            [[ $count == 3 ]]
            confirm "Permanently remove p3 and grow p2. Confirm rollback tests and save recent changes first."
            layout 3
        fi
        secret "LUKS passphrase" | cryptsetup open --key-file - "$p2" cryptroot
        mount_volumes
        if [[ $action == recover ]]; then
            echo "Mounted at /mnt. Use nixos-enter --root /mnt for repairs."
            exit
        fi
        start=$(cat /mnt/var/lib/full-disk-start)
        [[ $start =~ ^[0-9]+$ && -f /mnt/var/lib/full-disk-verified && -s /mnt/boot/loader/entries/rollback.conf ]]
        (( $(date +%s) >= start + trialDays * 86400 )) || die "Trial period incomplete"
        before=$(bytes "$p2")
        umount -R /mnt
        cryptsetup close cryptroot
        idle
        layout 3
        sgdisk -d 3 "$disk"
        echo ',+' | sfdisk --no-reread -N 2 "$disk"
        udevadm settle
        (( $(bytes "$p2") > before ))
        secret "Unlock expanded p2" | cryptsetup open --key-file - "$p2" cryptroot
        mount_volumes
        btrfs filesystem resize max /mnt
        rm /mnt/boot/loader/entries/rollback.conf /mnt/boot/EFI/rollback/{linux,initrd}
        btrfs filesystem usage /mnt
        ;;
esac
sync
if [[ $action == migrate || $action == finalize || $action == install ]]; then
    umount -R /mnt
    cryptsetup close cryptroot
    echo "$action completed. Power off before removing the USB drive."
fi
