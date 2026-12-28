#!/usr/bin/env bash
# Lets the Energy Meter sampler from Home Manager read the CPU energy counter on Arch.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
sudo install -m 644 "$script_dir/99-omarchy-energy-rapl.rules" /etc/udev/rules.d/
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=powercap --action=add
