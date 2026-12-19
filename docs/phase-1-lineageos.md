# Phase 1: unlock, recovery, LineageOS 14.1

**Result:** the tablet boots LineageOS 14.1 with no carrier apps.
**Status:** blocked on a recovery image (see below).

> [!WARNING]
> Unlocking the bootloader erases everything on the tablet.

## Recovery image blocker

The LineageOS install guide uses TWRP, and its download link (`dl.twrp.me/v521`) returns
404. As of 2026-12, twrp.me has no page or download folder for the V521, and the Internet
Archive's only capture of that folder (2024) is also a 404. There is no official TWRP for this
tablet.

**This repository now builds TWRP from source:** see [`twrp/`](../twrp/README.md). The image
builds, but has not been tested on a tablet yet. Its hardware checklist is the first job once
the bootloader is unlocked.

On firmware V52120n the bootloader refuses to flash or boot any image, and research found no V521
firmware that ever allowed it; see [recovery install research](recovery-install-research.md).

Fallbacks if it does not work on the hardware:

1. **Build LineageOS's own recovery image** from the `cm-14.1` sources (`mka recoveryimage`).
   It can sideload the signed LineageOS zip. Whether it can flash Magisk and NetHunter zips is
   unverified.
2. **Use a community TWRP build** only after vetting it: known author, published source, a
   hash to compare against, and a `fastboot boot` test before anything is flashed.

Whatever the source, **test-boot it first** with `fastboot boot <recovery>.img` and flash only
once it works. Whether the V521's bootloader accepts `fastboot boot` is unverified.

## Files

| File | How to get it |
|---|---|
| `lineage-14.1-20181124-nightly-v521-signed.zip` | `.\scripts\fetch.ps1` or `scripts/fetch.sh` (SHA-256 checked) |
| A V521 recovery image | Built by [`twrp/build-twrp.sh`](../twrp/README.md) (untested on hardware) |
| platform-tools | [Phase 0](build-host.md#flashing-tools) |

## Steps

1. **Prepare.** Charge to 60% or more, check the battery for swelling, and copy off anything
   you want to keep.
2. **Check that unlocking is possible.** Settings → About tablet → tap *Build number* seven
   times, then look in Settings → Developer options for **OEM unlock**. If it is missing, stop:
   this plan depends on it. Note which Android version the tablet runs while you are there.
3. **Firmware.** The LineageOS 14.1 build was made against LG's Android 7.0 firmware (its
   installer prints `b3_tmo_us/b3:7.0/NRD90U`), so a tablet still on 6.0.1 should take LG's 7.0
   update first. One third-party project roots the V521 on 7.0 with exploits instead of an
   unlock, which may mean 7.0 makes unlocking harder (unverified). Check step 2 again after
   updating, before going further.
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
6. **Flash recovery,** after test-booting it:

   ```sh
   adb reboot bootloader
   fastboot boot <recovery>.img       # test first
   fastboot flash recovery <recovery>.img
   ```

   Go straight into recovery after flashing (button combination in [device.md](device.md#button-combinations)).
   Booting into stock Android first can overwrite the new recovery.
7. **Back up, then wipe.** In TWRP, back up **Boot**, **EFS** and **Persist** and copy the
   backup off the tablet (EFS holds the IMEI, so never commit it). Then use Wipe → Advanced
   to wipe System, Data, Cache and Dalvik. If Data will not mount (stock Android encrypts it,
   and this TWRP cannot decrypt), use Wipe → **Format Data** first.
8. **Install LineageOS:**

   ```sh
   adb push downloads/lineage-14.1-20181124-nightly-v521-signed.zip /sdcard/
   ```

   Install the zip from recovery, then reboot. The first boot takes several minutes.

## Checkpoint

- [ ] Tablet boots LineageOS 14.1
- [ ] Wi-Fi, touch, audio and (with a SIM) LTE work
- [ ] Stock boot and EFS backups are stored off the tablet and outside this repository

Next: [Phase 2: root and NetHunter Lite](phase-2-nethunter-lite.md).
