set -euo pipefail
export LC_ALL=C
mountpoint -q /home
mountpoint -q /.snapshots
cd /.snapshots
shopt -s nullglob
for spec in daily:7:%F weekly:4:%G-W%V monthly:3:%Y-%m; do
    IFS=: read -r period keep format <<< "$spec"
    target="home-$period-$(date +"$format")"
    if [[ ! -e $target ]]; then
        available=$(df -B1 --output=avail . | tail -1)
        if (( available < 10 * 1024 ** 3 )); then
            echo "Skipping $period snapshot: less than 10 GiB available" >&2
        else
            btrfs subvolume snapshot -r /home "$target"
        fi
    fi
    # Prune only managed names, even on repeated runs in the same period.
    snapshots=()
    for path in home-"$period"-[0-9]*; do
        case "$path" in
            home-daily-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]|\
            home-weekly-[0-9][0-9][0-9][0-9]-W[0-9][0-9]|\
            home-monthly-[0-9][0-9][0-9][0-9]-[0-9][0-9]) snapshots+=("$path") ;;
        esac
    done
    while (( ${#snapshots[@]} > keep )); do
        btrfs subvolume delete "${snapshots[0]}"
        snapshots=("${snapshots[@]:1}")
    done
done
