# Risks, fallbacks and unbricking

Each risk below has a fallback that leaves the tablet usable.

| Risk | Fallback |
|---|---|
| Download keeps failing (`SlowDownRead`, HTTP 503) | The fetch scripts try every listed source, and the Internet Archive copy comes first. Run again later to resume, or build from source (Phase 3). |
| Hash mismatch | Do not flash. The fetch scripts rename the file to `.bad`; delete it and download again. |
| Source-built TWRP misbehaves on the tablet | Use the fallbacks in [Phase 1](phase-1-lineageos.md#recovery-image-blocker), and record what failed in the [TWRP checklist](../twrp/README.md#hardware-checklist). |
| Bootloop after installing LineageOS | Boot to recovery (Volume Down + Power, release Power at the LG logo, then hold it again; then Yes, Yes on the reset screen), wipe, and reflash. That screen asks recovery to wipe `/data`; this project's TWRP ignores it ([details](../twrp/README.md#getting-into-twrp-with-the-keys)). |
| Soft brick, no recovery | Restore stock with LGUP and a V521 KDZ in download mode: the pinned [V52120f KDZ](downloads.md#stock-firmware-unbrick-safety-net) (`firmware-stock`). |
| recowvery stops partway, or `dd` hits the wrong partition | Download mode, then flash the V52120f KDZ again with LGUP **Upgrade** (it refuses Refurbish for this KDZ). See [Installing TWRP with recowvery](install-twrp-recowvery.md#if-it-goes-wrong). |
| TWRP does not come up (black screen, or a reboot into Android) | Normal boot restores stock recovery; nothing is lost. Read the failed boot's kernel log with the permissive-boot loop in [Installing TWRP with recowvery](install-twrp-recowvery.md#4-write-twrp). |
| NetHunter app fails on Android 7.1 | Use an older generic armhf (32-bit) NetHunter release. |
| Kernel will not compile | Stay on NetHunter Lite (Phase 2). Fix one error at a time, and check Kali's patch notes for 3.x kernels. |
| Custom kernel bootloops, or hangs on the LG logo | Get into TWRP with the keys, then write the saved boot image back ([Phase 4](phase-4-nethunter-kernel.md#if-the-new-kernel-does-not-boot)). A kernel linked with gold hangs exactly like this. |
| Storage fills up | Use the minimal rootfs, move captures off the tablet, and install tools on demand. |

## Before any flashing step

- Keep TWRP backups of stock `boot` and EFS **off the tablet** before wiping (Phase 1, step 7).
- Never put those backups in this repository. EFS holds the IMEI, and the PII scanner blocks
  backup files.
- Charge to 60% or more, and stop if the battery or back cover is swollen.
