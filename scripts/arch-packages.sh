#!/usr/bin/env bash
# Reads scripts/arch-packages.txt, the pacman packages of the work PC.
#   list   prints the packages from the Arch repositories
#   aur    prints the packages from the AUR
#   diff   compares the list with the system and exits with 1 if they differ
set -euo pipefail

list=$(dirname -- "${BASH_SOURCE[0]}")/arch-packages.txt

# The AUR section is the last one in the file.
repo_packages() { sed '/^# AUR$/,$d; /^#/d' "$list" | tr -s ' ' '\n' | sed '/^$/d'; }
aur_packages() { sed '1,/^# AUR$/d; /^#/d' "$list" | tr -s ' ' '\n' | sed '/^$/d'; }

case ${1:-} in
    list) repo_packages ;;
    aur) aur_packages ;;
    diff)
        command -v pacman > /dev/null || { echo "This command is only for Arch Linux." >&2; exit 2; }
        listed=$({ repo_packages; aur_packages; } | LC_ALL=C sort -u)
        installed=$(pacman -Qq | LC_ALL=C sort)
        explicit=$(pacman -Qqe | LC_ALL=C sort)
        missing=$(LC_ALL=C comm -23 <(echo "$listed") <(echo "$installed"))
        extra=$(LC_ALL=C comm -13 <(echo "$listed") <(echo "$explicit"))
        [[ -z $missing ]] || printf 'In the list, not installed:\n%s\n' "$missing"
        [[ -z $extra ]] || printf 'Installed, not in the list:\n%s\n' "$extra"
        [[ -z $missing && -z $extra ]] || exit 1
        echo "The system matches scripts/arch-packages.txt."
        ;;
    *) echo "Usage: arch-packages.sh list|aur|diff" >&2; exit 2 ;;
esac
