set -euo pipefail
export LC_ALL=C
mountpoint -q /home
mountpoint -q /.snapshots
cd /.snapshots
shopt -s nullglob
for spec in daily:7:%F weekly:4:%G-W%V monthly:3:%Y-%m; do
    IFS=: read -r period keep format <<< "$spec"
    target="home-$period-$(date +"$format")"
    snapshots=(home-"$period"-[0-9]*)
    while (( ${#snapshots[@]} >= keep )) && [[ ! -e $target ]]; do
        btrfs subvolume delete "${snapshots[0]}"
        snapshots=("${snapshots[@]:1}")
    done
    # Leave headroom for normal writes when the shared pool fills up.
    available=$(df -B1 --output=avail . | tail -1)
    if (( available < 10 * 1024 ** 3 )); then
        echo "Skipping $period snapshot: less than 10 GiB available" >&2
        continue
    fi
    [[ -e $target ]] || btrfs subvolume snapshot -r /home "$target"
done
