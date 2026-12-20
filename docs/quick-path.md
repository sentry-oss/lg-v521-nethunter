# Quick path: a stock V521 to NetHunter with our kernel, no build host

This gets a T-Mobile LG G Pad X 8.0 (V521) to the state this project reached on 2026-12-20, using
the files this project built and tested instead of building them yourself: no Ubuntu build distro,
no kernel or TWRP build. The full method, with every build, is Phases 0 to 5 in the
[README](../README.md#roadmap); each step below links to its detailed guide.

The end state: LineageOS 14.1, root with Magisk 25.2, Kali NetHunter 2026.3, and this project's
NetHunter kernel (HID keyboard and mouse, mac80211 injection, USB Wi-Fi and Bluetooth drivers).

> [!WARNING]
> This erases the tablet. The two risky moments are the LGUP flash and the recovery write; the
> V52120f KDZ is the way back from both. Read each linked guide before its step.

## What you need

- The tablet, charged to 60 % or more, and a USB cable.
- A **Windows PC** for LGUP (step 2): LG's flashing tool runs only on Windows.
- A **Linux machine with adb** for step 3, for example any Linux PC, a Raspberry Pi with Kali, or
  any WSL distro with [usbipd-win](https://github.com/dorssel/usbipd-win). Windows itself is a
  poor fit there: antivirus software deletes `dirtycow`.
- About two hours.

## Downloads

Every file is pinned by SHA-256 in [`manifest/downloads.txt`](../manifest/downloads.txt); the
fetch scripts check it and rename a bad copy to `.bad`.

On Windows, in PowerShell from this repository:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\get-platform-tools.ps1
.\scripts\fetch.ps1 firmware-stock lgup lg-driver uppercut lineage magisk-v25.2 nethunter-armhf twrp-v521 nethunter-kernel
```

On the Linux machine:

```bash
sudo apt install adb unzip
scripts/fetch.sh twrp-v521 recowvery-v521
```

| id | What it is |
|---|---|
| `firmware-stock`, `lgup`, `lg-driver`, `uppercut` | LG's V52120f firmware and the tools to flash it |
| `lineage` | LineageOS 14.1 for the V521 (the last official build) |
| `magisk-v25.2` | Magisk 25.2 (not newer: newer versions cannot unpack this tablet's boot image) |
| `nethunter-armhf` | Kali NetHunter 2026.3, generic 32-bit, minimal |
| `twrp-v521` | **This project's TWRP 3.7.0_9**, the first for the V521 (ignores LG's wipe request) |
| `recowvery-v521` | **This project's recowvery build**, 32-bit, to write TWRP from Android |
| `nethunter-kernel` | **This project's NetHunter kernel installer** for TWRP (kernel + modules + firmware) |
| `nethunter-modules`, `kernel-source` | The modules alone (Magisk module), and the kernel's GPL source |

## Steps

1. **Check the bootloader and turn on USB debugging.** Settings → About tablet → tap *Build
   number* seven times; Developer options → **OEM unlock** and **USB debugging** on. If
   `adb shell getprop ro.boot.flash.locked` prints `1`, unlock it first:
   [Phase 1, steps 2 to 5](phase-1-lineageos.md#steps).
   *Checkpoint:* `adb devices` lists the tablet.

2. **Downgrade to V52120f with LGUP, in Upgrade mode** (it refuses Refurbish for this KDZ):
   [Installing TWRP with recowvery, step 1](install-twrp-recowvery.md#1-downgrade-to-v52120f-with-lgup),
   then [step 2](install-twrp-recowvery.md#2-prepare-the-downgraded-tablet). Keep Wi-Fi off
   afterwards so the tablet cannot update itself again.
   Before flashing, `adb shell getprop ro.lge.swversion_arb` must print `ARB01`; if it is higher,
   stop: flashing below a raised anti-rollback index can hard-brick the tablet.
   *Checkpoint:* `adb shell getprop ro.lge.swversion` prints `V52120f`.

3. **Write TWRP with recowvery**, on the Linux machine, tablet on USB:

   ```bash
   unzip downloads/recowvery-v521-armv7.zip -d downloads/
   (cd downloads/recowvery-v521-armv7 && sha256sum -c SHA256SUMS)
   sudo RECOWVERY_OUT="$PWD/downloads/recowvery-v521-armv7" bash twrp/flash/install-twrp.sh downloads/twrp-3.7.0_9-v521-20261220.img
   ```

   What it does and what to watch for:
   [step 3](install-twrp-recowvery.md#3-check-the-files-recowvery-replaces) and
   [step 4](install-twrp-recowvery.md#4-write-twrp).
   *Checkpoint:* the tablet boots into TWRP 3.7.0_9.

4. **In TWRP: back up the device-unique partitions, format Data, install LineageOS:**
   [step 5](install-twrp-recowvery.md#5-in-twrp) and
   [step 6](install-twrp-recowvery.md#6-install-lineageos-141). Keep that backup off the tablet
   and private: it holds the IMEI.
   *Checkpoint:* LineageOS 14.1 boots; turn on USB debugging again.

5. **Root with Magisk 25.2** and set its prompt timeout to 60 seconds:
   [Phase 2, steps 1 and 2](phase-2-nethunter-lite.md#steps). Decline every offer to update Magisk.
   *Checkpoint:* `adb shell su -c id` prints `uid=0(root)`.

6. **Install NetHunter as a Magisk module**, open the app, grant root, start the Kali chroot:
   [Phase 2, steps 3 to 5](phase-2-nethunter-lite.md#steps).
   *Checkpoint:* Kali Chroot Manager shows `Running!`.

7. **Install this project's NetHunter kernel** from TWRP:

   ```bash
   adb push downloads/v521-nethunter-installer-3.10.84-nethunter.zip /sdcard/
   adb reboot recovery
   adb shell twrp install /sdcard/v521-nethunter-installer-3.10.84-nethunter.zip
   adb reboot
   ```

   It saves the current boot image to `/sdcard/V521-NetHunter/` first; what it does:
   [Phase 5](phase-5-package-and-test.md#what-the-installer-does).
   *Checkpoint:* `adb shell uname -r` prints `3.10.84-nethunter`, and
   `adb shell su -c cat /data/adb/modules/v521-nethunter-modules/load.log` lists 14 `loaded`.

8. **Test** as in [Phase 5's test table](phase-5-package-and-test.md#test): the chroot, HID, and a
   USB Wi-Fi adapter in the top port with [`nethunter/wifi-selftest.sh`](../nethunter/wifi-selftest.sh).
   Only against your own computer and network.

9. **Make a TWRP backup** of Boot, System, Data and Cache, and copy it to a PC. Keep it private:
   its folder name is the tablet's serial number.

## If something goes wrong

[Risks, fallbacks and unbricking](recovery.md). With this project's TWRP on the tablet, Volume
Down + Power (let go of Power at the LG logo, press it again) and **Yes, Yes** on LG's Factory data
reset screen opens TWRP without wiping anything.

## About the prebuilt files

Built by this repository's scripts from pinned sources, so anyone can rebuild them and compare:
[`twrp/build-twrp.sh`](../twrp/build-twrp.sh), [`twrp/build-recowvery.sh`](../twrp/build-recowvery.sh),
[`kernel/build-kernel.sh`](../kernel/build-kernel.sh) `--nethunter`, then
[`make-modules-zip.sh`](../kernel/make-modules-zip.sh),
[`make-installer-zip.sh`](../kernel/make-installer-zip.sh) and
[`make-source-tarball.sh`](../kernel/make-source-tarball.sh). Their licences:

- **TWRP image:** TWRP (Apache-2.0 and GPL parts) with LG's V52120f kernel (GPL-2.0; LG publishes
  its source at [opensource.lge.com](https://opensource.lge.com), model V521).
- **recowvery:** built from jcadduono's dirtycow and libbootimg repositories, pinned in
  `build-recowvery.sh`; the zip's README lists the commits.
- **Kernel and modules:** GPL-2.0; the complete source is the `kernel-source` download.
- **Firmware and the NetHunter Store privileged extension** inside the kernel zips: see the
  `THIRD-PARTY.txt` and `licenses/` in each zip.
