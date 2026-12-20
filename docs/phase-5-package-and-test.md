# Phase 5: package, flash and test

**Result:** one zip, flashed in TWRP, that turns LineageOS 14.1 + Magisk + NetHunter Lite
([Phase 2](phase-2-nethunter-lite.md)) into full NetHunter with the [Phase 4](phase-4-nethunter-kernel.md)
kernel: HID, mac80211 injection, USB Wi-Fi and Bluetooth drivers.
**Needs:** this project's TWRP on the recovery partition, LineageOS 14.1, Magisk 25.2 and the
NetHunter 2026.3 module (Phase 2), and the Phase 4 build host.
**Status:** works on a real V521 (2026-12-20): built, flashed with `twrp install`, booted, and the
modules and the Store extension came up.

## What the installer does

`v521-nethunter-installer-<release>.zip` runs [`kernel/installer/update-binary`](../kernel/installer/update-binary)
in TWRP:

1. Checks that the device is a V521 (`v521` or `b3`), that the zip's kernel is an ARM zImage, and
   that the boot partition holds a header-v0 Android boot image with 2048-byte pages.
2. Saves the current boot image to `/sdcard/V521-NetHunter/boot-before-<release>-<time>.img` and
   checks the copy.
3. Builds the new boot image: the current header and **ramdisk kept byte for byte** (so the
   installed Magisk stays as it is), only the kernel replaced, and the header's kernel size and ID
   updated.
4. Writes it to `boot`, reads it back, and writes the saved image back if they differ.
5. Installs the Magisk module `v521-nethunter-modules` (active after reboot): the 14 kernel
   modules, their firmware, a `service.sh` that loads them at boot for this kernel release only,
   and the NetHunter Store privileged extension in `system/priv-app`.

To undo: in TWRP, **Install → Install Image**, pick the saved `boot-before-…img`, flash to
**Boot**; then remove the module in the Magisk app.

### Why not AnyKernel3

Kernel zips usually use [AnyKernel3](https://github.com/osm0sis/AnyKernel3) and `magiskboot`. On this
tablet that fails in two ways (tested on a copy of the boot image, 2026-12-20):

- The `magiskboot` in current AnyKernel3 cannot unpack LineageOS's zImage (exit 1, the same gzip
  error as Magisk v31.1's), and then misses that the ramdisk is Magisk-patched.
- Kali's older `magiskboot` unpacks it, but when the original kernel is a zImage it treats a
  replacement zImage as a raw kernel and gzips it again inside the old one. AnyKernel3's own
  `zImage-dtb` path does exactly this, and the result would not boot.

A header-v0 boot image is a simple container, so the installer edits it with `dd` instead.

## Build the zips

Inside `wsl -d lineage-build`, from the repository:

```bash
bash kernel/build-kernel.sh --nethunter   # kernel and signed modules
bash kernel/make-modules-zip.sh           # downloads/v521-nethunter-modules-<release>.zip
bash kernel/make-installer-zip.sh         # downloads/v521-nethunter-installer-<release>.zip
```

`make-modules-zip.sh` also needs the pinned NetHunter zip (`scripts/fetch.sh nethunter-armhf`)
for the Store privileged extension, and downloads the firmware listed in
[`firmware.sha256`](../kernel/firmware.sha256). `make-installer-zip.sh` refuses a modules zip from
another build: the kernel loads only modules signed with its own build key.

The modules zip on its own installs through Magisk (`magisk --install-module`), for a tablet that
already runs the matching kernel.

## Flash

1. Copy the installer zip to the tablet, for example `adb push <zip> /sdcard/V521-NetHunter/`.
2. `adb reboot recovery`, then in TWRP **Install** the zip, or `adb shell twrp install /sdcard/V521-NetHunter/<zip>`.
3. Reboot. The first boot moves the Magisk module into place.

Check: `adb shell cat /proc/version` shows `3.10.84-nethunter`, and
`/data/adb/modules/v521-nethunter-modules/load.log` lists 14 `loaded` lines.

## Test

| Test | How | Result on a V521 (2026-12-20) |
|---|---|---|
| Kernel boots | `cat /proc/version` | Pass |
| Modules load at boot | `load.log` in the module folder | Pass, 14 of 14 |
| Kali chroot | NetHunter app → Kali Chroot Manager | Pass (`Running!`, 8 mounts) |
| HID keyboard and mouse | add `hid` to the USB functions, connect to a PC | Pass: Windows shows a HID keyboard and mouse (no text sent) |
| USB Wi-Fi | Netgear A6100 in the full-size port, `iw dev wlan1 set type monitor` | Pass, ~990 frames in 5 s |
| Injection | `aireplay-ng -9` against our own access point | Pass, 30/30 |
| Adapter removed while up | `ip link set wlan1 up`, then pull the adapter | Pass with the prima fix (kernel oops and reset before it; see below) |
| NetHunter Store installs | Store → install an app | Pass (extension privileged, `INSTALL_PACKAGES` granted) |
| KeX | NetHunter KeX → start server | Not tried (2 GB RAM; it was too heavy on stock) |
| Other USB Wi-Fi chips, USB Bluetooth | AR9271, RTL8188EUS, RT2800, RTL8187, dongles | Not tried |

Run the HID and injection tests only against your own computer and network.

**Adapter removal crash, fixed in the kernel.** Removing a USB Wi-Fi adapter (or plugging in a PC
cable, which switches the shared USB controller away from host mode) unregistered `wlan1`, and the
tablet's own Wi-Fi driver (Qualcomm prima) handled that event as if `wlan1` were one of its own
interfaces: `Unable to handle kernel paging request` in `vos_lock_acquire`, then a watchdog reset.
[`prima-netdev-notifier-own-wiphy-only.patch`](../patches/prima-netdev-notifier-own-wiphy-only.patch)
makes prima ignore interfaces that are not on its own wiphy.

## Later

- Done 2026-12-20: the installer zip, the modules zip and the kernel's source tarball are in the
  GitHub Release `v521-2026.12.20`, pinned in [`manifest/downloads.txt`](../manifest/downloads.txt)
  (ids `nethunter-kernel`, `nethunter-modules`, `kernel-source`). The release copies add licence
  files only; the kernel and modules are the ones tested here.
- Consider a merge request to Kali's `kali-nethunter-kernels` so the V521 gets an official entry.
