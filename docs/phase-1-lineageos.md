# Phase 1: unlock, recovery, LineageOS 14.1

**Result:** the tablet boots LineageOS 14.1 with no carrier apps.
**Status: done on a V521** (2026-12-19), with this repository's TWRP, written by recowvery after a
downgrade to V52120f. LineageOS 14.1 (Android 7.1.2, security patch 2018-11-05) boots.

> [!WARNING]
> Unlocking the bootloader erases everything on the tablet.

## Recovery image blocker

The LineageOS install guide uses TWRP, and its download link (`dl.twrp.me/v521`) returns
404. As of 2026-12, twrp.me has no page or download folder for the V521, and the Internet
Archive's only capture of that folder (2024) is also a 404. There is no official TWRP for this
tablet.

**This repository builds TWRP from source** ([`twrp/`](../twrp/README.md)), and it works on the
hardware: a 32-bit build with LG's own V52120f kernel. Its
[hardware checklist](../twrp/README.md#hardware-checklist) records what was tested.

On firmware V52120n the bootloader refuses to flash or boot any image, and research found no V521
firmware that ever allowed it; see [recovery install research](recovery-install-research.md).
The image goes on from inside Android instead: downgrade to V52120f, then write it with
recowvery. See [Installing TWRP with recowvery](install-twrp-recowvery.md).

Fallbacks if it does not work on the hardware:

1. **Build LineageOS's own recovery image** from the `cm-14.1` sources (`mka recoveryimage`).
   It can sideload the signed LineageOS zip. Whether it can flash Magisk and NetHunter zips is
   unverified.
2. **Use a community TWRP build** only after vetting it: known author, published source and a
   hash to compare against.

There is no way to test-boot an image first: the bootloader refuses `fastboot boot` too
(tested on V52120n). Keep the V52120f KDZ at hand, so a recovery that does not work can be
undone with LGUP.

## Files

| File | How to get it |
|---|---|
| `lineage-14.1-20181124-nightly-v521-signed.zip` | `.\scripts\fetch.ps1` or `scripts/fetch.sh` (SHA-256 checked) |
| A V521 recovery image | Built by [`twrp/build-twrp.sh`](../twrp/README.md) (tested on a V521) |
| Files for installing it | See [Installing TWRP with recowvery](install-twrp-recowvery.md#files) |
| platform-tools | [Phase 0](build-host.md#flashing-tools) |

## Steps

1. **Prepare.** Charge to 60% or more, check the battery for swelling, and copy off anything
   you want to keep.
2. **Check that unlocking is possible.** Settings → About tablet → tap *Build number* seven
   times, then look in Settings → Developer options for **OEM unlock**. If it is missing, stop:
   this plan depends on it. Note which Android version the tablet runs while you are there.
3. **Firmware.** The LineageOS 14.1 build was made against exactly LG's V52120f (its installer
   prints `lge/b3_tmo_us/b3:7.0/NRD90U/1634416244b13`), the firmware the TWRP install in step 6
   downgrades to anyway. A tablet still on 6.0.1 should take LG's 7.0 update first.
4. **Enable unlocking.** In Developer options, turn on **OEM unlock** and **USB debugging**.
5. **Unlock the bootloader,** unless it already is: `adb shell getprop ro.boot.flash.locked`
   returns `0` on an unlocked tablet, and the OEM unlock switch is then on and greyed out
   (see [checking a tablet's state](device.md#checking-a-tablets-state)). Unlocking erases the tablet.

   ```sh
   adb reboot bootloader
   fastboot devices
   fastboot oem unlock
   ```

   Confirm on the tablet's screen, then let it reboot and pass through setup.
6. **Install recovery** with [Installing TWRP with recowvery](install-twrp-recowvery.md):
   `fastboot flash` and `fastboot boot` do not work on this bootloader. That guide downgrades
   to V52120f and ends by booting straight into TWRP (booting stock Android first lets it
   restore the stock recovery).
7. **Back up, then wipe.** Copy the device-unique partitions (`modemst1`, `modemst2`, `fsg`,
   `fsc`, `persist`, `devinfo`, `laf`, `misc`) off the tablet, raw over adb
   ([commands](install-twrp-recowvery.md#5-in-twrp)). EFS holds the IMEI, so never commit them.
   Then Format Data (stock Android encrypts it, and this TWRP cannot decrypt), and wipe System,
   Cache and Dalvik.
8. **Install LineageOS** from the microSD card with TWRP
   ([commands](install-twrp-recowvery.md#6-install-lineageos-141)), then reboot. The first boot
   takes several minutes.

## Checkpoint

- [x] Tablet boots LineageOS 14.1 (2026-12-19)
- [ ] Wi-Fi, touch, audio and (with a SIM) LTE work: touch works (setup wizard); the rest is
      still to be checked
- [x] Stock boot and EFS backups are stored off the tablet and outside this repository

Next: [Phase 2: root and NetHunter Lite](phase-2-nethunter-lite.md).
