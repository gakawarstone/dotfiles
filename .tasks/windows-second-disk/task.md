# install Windows on a 200 GB partition of the second PC disk

- STATUS: OPEN
- PRIORITY: 3
- BLOCKED BY: the move of the PC to NixOS (PR #107)

This is an idea. No installation date is set.

The move to NixOS uses this disk for a copy of the PC's data. Installing Windows
earlier could erase the only copy.

The second disk in the work PC is a WALRAM 480GB SATA SSD. The previous Windows
installation lagged badly once the disk was more than 60 to 70% full. A smaller
partition would leave the rest of the disk free for the SSD's write cache.

## Test results

On 2026-12-28 a test erased the disk, filled it, read it back and compared every
page. It found no corrupted pages, I/O errors or SMART error counts. The disk
works, but long writes are slow.

| Disk filled | Sequential write | Median small synced write during the fill |
| --- | --- | --- |
| up to 25% | about 450 MB/s | 17 ms |
| 30 to 95% | about 33 MB/s | about 340 ms |
| 95 to 100% | 24 MB/s | 355 ms |

The fast cache lasted for about 120 GB of continuous writes on the empty disk.
With 200 GB used, an estimated 70 GB of cache would remain. Nobody has measured
that number. Larger downloads would still drop to about 33 MB/s.

The disk was empty and trimmed on 2026-12-28, before the move.

## Plan

1. Check that the move to NixOS is finished, regular backups work and the copy on
   the WALRAM disk is no longer needed.
2. Disconnect the Samsung 990 PRO or disable it in the BIOS. Otherwise the
   Windows installer may put its boot loader there.
3. Create a 204800 MB partition on the WALRAM disk and install Windows.
4. Leave the remaining space unallocated. Do not extend C: into it or install
   NixOS there.
5. Reconnect the Samsung and put it first in the boot order.

Keep 30 to 40 GB free on C:. Store important files elsewhere, because the test
did not cover months without power.

### Acceptance criteria

- [ ] About 280 GB of the WALRAM disk is unallocated.
- [ ] The PC boots its main system from the Samsung by default.
- [ ] Windows boots from the WALRAM disk.
- [ ] Windows stays responsive during an update with C: more than 70% full.
