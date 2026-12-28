# Energy Meter

Home Manager provides the Quickshell window, its launcher entry, the `omaenergy`
backend and the user sampler on the laptop and the PC. The sampler needs a udev
rule that grants the `wheel` group read access to package-level RAPL energy
counters. NixOS includes the rule. On Arch, install it once:

```sh
make bootstrap INSTALLERS=energy-meter
```

Apply the configuration with `make switch`, then check the sampler:

```sh
systemctl --user status omarchy-energy.service
omaenergy status
omaenergy now
```

Open Win+Space, then choose Energy Meter. The gear sets the electricity price.
The default tariff is a placeholder. Collection starts when the sampler first runs;
earlier energy usage cannot be recovered. If the service cannot read RAPL
immediately after a switch, reboot so the udev rule applies to the device and the
`wheel` group membership is present in the new login session.

The samples are in `~/.local/share/omarchy-energy/energy.db`. Copy them with SQLite,
because recent samples are still in the `-wal` file next to it:

```sh
sqlite3 ~/.local/share/omarchy-energy/energy.db ".backup energy-backup.db"
```

The package includes an NVIDIA backend with NVML lifecycle fixes. Failed GPU
probes release NVML immediately; a usable sensor keeps it initialized until process
exit. The NVIDIA library comes from the NixOS graphics driver path or, on Arch, from
`/usr/lib`. Mock-based package tests cover probing, retries and cleanup without a
GPU. The PC reads its RTX 4070 SUPER; NVIDIA hardware has not been verified on the
laptop.
