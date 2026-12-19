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

Options, roughly in order of preference:

1. **Build TWRP from source** for the V521 on the Phase 0 build host, using the LineageOS
   `cm-14.1` device tree as the starting point. This moves part of Phase 0 ahead of Phase 1.
2. **Build LineageOS's own recovery image** from the `cm-14.1` sources (`mka recoveryimage`).
   It can sideload the signed LineageOS zip. Whether it can flash Magisk and NetHunter zips is
   unverified.
3. **Use a community TWRP build** only after vetting it: known author, published source, a
   hash to compare against, and a `fastboot boot` test before anything is flashed.

Whatever the source, **test-boot it first** with `fastboot boot <recovery>.img` and flash only
once it works. Whether the V521's bootloader accepts `fastboot boot` is unverified.

## Files

| File | How to get it |
|---|---|
| `lineage-14.1-20181124-nightly-v521-signed.zip` | `.\scripts\fetch.ps1` or `scripts/fetch.sh` (SHA-256 checked) |
| A V521 recovery image | See the blocker above |
| platform-tools | [Phase 0](build-host.md#flashing-tools) |

## Steps

1. **Prepare.** Charge to 60% or more, check the battery for swelling, and copy off anything
   you want to keep.
2. **Firmware (unverified).** If the tablet is still on Android 6.0.1, consider taking LG's
   Android 7.0 update first so the firmware under LineageOS 14.1 matches what it was built
   against.
3. **Enable developer options.** Settings → About tablet → tap *Build number* seven times.
   Then in Settings → Developer options, turn on **OEM unlock** and **USB debugging**.
4. **Unlock the bootloader.** This erases the tablet.

   ```sh
   adb reboot bootloader
   fastboot devices
   fastboot oem unlock
   ```

   Confirm on the tablet's screen, then let it reboot and pass through setup.
5. **Flash recovery,** after test-booting it:

   ```sh
   adb reboot bootloader
   fastboot boot <recovery>.img       # test first
   fastboot flash recovery <recovery>.img
   ```

   Go straight into recovery after flashing (button combination in [device.md](device.md#button-combinations)).
   Booting into stock Android first can overwrite the new recovery.
6. **Back up, then wipe.** In TWRP, back up **boot** and **EFS** if offered and copy the
   backup off the tablet (EFS holds the IMEI, so never commit it). Then use Wipe → Advanced
   to wipe System, Data, Cache and Dalvik.
7. **Install LineageOS:**

   ```sh
   adb push downloads/lineage-14.1-20181124-nightly-v521-signed.zip /sdcard/
   ```

   Install the zip from recovery, then reboot. The first boot takes several minutes.

## Checkpoint

- [ ] Tablet boots LineageOS 14.1
- [ ] Wi-Fi, touch, audio and (with a SIM) LTE work
- [ ] Stock boot and EFS backups are stored off the tablet and outside this repository

Next: [Phase 2: root and NetHunter Lite](phase-2-nethunter-lite.md).
