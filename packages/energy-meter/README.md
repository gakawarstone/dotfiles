# Energy Meter

A Quickshell window for live power, a recent power graph, and energy and cost by day, week, month, or year. Open it from Win+Space. The gear opens the electricity price setting.

Home Manager installs the sampler and its user service on both machines, see the [setup guide](../../nix/docs/energy-meter.md).

## Files

- `qml/EnergyMeter.qml`: the window. `configs/quickshell/.config/quickshell/EnergyMeter.qml` links here so Quickshell can load it.
- `install.sh`: gives the `wheel` group read access to the CPU energy counter on Arch, using `99-omarchy-energy-rapl.rules`.
