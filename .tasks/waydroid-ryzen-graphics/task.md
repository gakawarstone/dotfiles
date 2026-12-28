# run Waydroid on the Ryzen's integrated graphics

- STATUS: OPEN
- PRIORITY: 3

Waydroid does not support the NVIDIA driver, so the CPU draws Clash Royale. The
Ryzen 9 7900 has integrated AMD graphics, which Waydroid could use through Mesa.

## Measurements

Taken on 2026-12-28 over 8 seconds in the running game. The Android compositor
used another one to two threads. Nobody has measured the frame rate.

| Android screen | Load of the game, out of 24 threads |
| --- | --- |
| 1246x1356, a tiled window | about 11 |
| 624x678, half of each side | about 5 |

## Why Linux does not see the AMD graphics

Checked on 2026-12-28 on an ASUS ROG STRIX B650E-F GAMING WIFI with BIOS 3222
from 2025-03-05:

- `lspci` lists only the RTX 4070 SUPER. `/dev/dri` has one card, which uses the
  `nvidia` driver.
- No kernel parameter or modprobe rule that disables the AMD graphics was found.
- `linux-firmware-amdgpu` and `mesa` are installed, `vulkan-radeon` is not.

The device is missing from the PCI bus, so the firmware hides it and no Linux
driver can enable it. The BIOS option is probably set to `Auto`, which turns the
integrated graphics off when a graphics card is present. Confirm this in the BIOS.

## Plan

1. Enable Integrated Graphics in the BIOS. Leave the monitors connected to the
   NVIDIA card.
2. Check that `lspci` and `/dev/dri` show the AMD graphics, and that the desktop
   and games still use the NVIDIA card.
3. Set `drm_device` in `/var/lib/waydroid/waydroid.cfg` to the AMD render node and
   run `sudo waydroid upgrade --offline`.
4. Compare the CPU load and the frame rate with software rendering.

The picture may not reach a monitor connected to the NVIDIA card. In that case,
restore the old setting and open the game in a smaller window instead.

### Acceptance criteria

- [ ] Linux shows the AMD graphics next to the NVIDIA card.
- [ ] The desktop and the NVIDIA card work as before.
- [ ] Clash Royale is visible and drawn by the AMD graphics, or this task records
      why that does not work and the game opens in a smaller window.
- [ ] The CPU load and the frame rate before and after are recorded here.
