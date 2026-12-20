# Phase 2: root and NetHunter Lite

**Result:** a usable NetHunter on LineageOS's own kernel: the Kali chroot, the NetHunter app,
KeX, and a USB Wi-Fi adapter. HID attacks and built-in injection need the custom kernel from
Phase 4.
**Needs:** Phase 1 done, and a working recovery (this repository's TWRP).
**Status:** root done on a V521 with Magisk 25.2 (2026-12-19); NetHunter next.

> [!IMPORTANT]
> LineageOS 14.1 on the V521 is **32-bit** (`armeabi-v7a`, 32-bit kernel), so every download
> below must be the 32-bit (`arm` / `armhf`) variant. arm64 builds will not run.

## Files

| File | Source | Verify |
|---|---|---|
| Magisk **v25.2** APK | `scripts/fetch.sh magisk-v25.2` (pinned; ships 32-bit ARM code). Not v31.1: its boot tool cannot unpack this tablet's 32-bit zImage | Same signing certificate as the digest-checked v31.1 ([details](downloads.md#pinned-files)) |
| `addonsu-remove-14.1-arm-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only needed if LineageOS's su add-on was flashed |
| NetHunter generic **armhf** installer, minimal Kali | [kali.org NetHunter downloads](https://www.kali.org/get-kali/#kali-mobile) | SHA-256 from kali.org. To confirm: whether the current release still offers armhf, or an older one is needed |

## Steps

1. **Root with Magisk 25.2.** If LineageOS's su add-on was flashed, flash
   `addonsu-remove-14.1-arm-signed.zip` first. Back up the boot partition, then flash the APK as a
   zip in TWRP; Magisk's installer runs from it:

   ```sh
   adb reboot recovery
   adb exec-out "dd if=/dev/block/bootdevice/by-name/boot 2>/dev/null" > lineage-boot-before-magisk.img
   adb push Magisk-v25.2.apk /external_sd/Magisk-v25.2.zip
   adb shell twrp install /external_sd/Magisk-v25.2.zip    # ends with "- Done"
   adb reboot
   adb install Magisk-v25.2.apk                             # the app; install it before any su request
   adb shell su -c id                                       # tap Grant on the tablet
   ```

   - **Install the app before the first `su` request.** A request made while the app is missing
     is rejected (`su: request rejected (2000)` in Magisk's log), and the "deny" is remembered. Fix
     it in the Magisk app: Superuser → switch **Shell** on.
   - **Decline any offer to update Magisk:** newer versions' boot tool fails on this tablet.
   - With v31.1 the installer stops at `! Unable to unpack boot image` before writing anything;
     only its harmless `addon.d` script is added to /system.
2. **Boot Android once** and complete setup.
3. **Flash the generic armhf NetHunter installer** from recovery:

   ```sh
   adb push kali-nethunter-<version>-generic-armhf-kalifs-minimal.zip /sdcard/
   ```

4. **Reboot,** open the NetHunter app, grant root, and let it finish setting up the chroot.
5. **If the current release fails on Android 7.1,** step back to an older generic armhf
   release from Kali's archive.

## Checkpoint

- [x] `su` works (`uid=0(root) … context=u:r:magisk:s0`, SELinux still enforcing; 2026-12-19)
- [ ] NetHunter app opens and the Kali chroot starts
- [ ] KeX desktop connects
- [ ] USB Wi-Fi adapter appears over OTG (`iw dev`)

Next: [Phase 3: build LineageOS from source](phase-3-build-lineageos.md) (optional), or go
straight to [Phase 4](phase-4-nethunter-kernel.md).
