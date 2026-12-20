# Phase 2: root and NetHunter Lite

**Result:** a usable NetHunter on LineageOS's own kernel: the Kali chroot, the NetHunter app,
KeX, and a USB Wi-Fi adapter. HID attacks and built-in injection need the custom kernel from
Phase 4.
**Needs:** Phase 1 done, and a working recovery (this repository's TWRP).

> [!IMPORTANT]
> LineageOS 14.1 on the V521 is **32-bit** (`armeabi-v7a`, 32-bit kernel), so every download
> below must be the 32-bit (`arm` / `armhf`) variant. arm64 builds will not run.

## Files

| File | Source | Verify |
|---|---|---|
| Magisk v31.1 APK | `scripts/fetch.sh magisk` (pinned; supports Android 7.0+ and ships 32-bit ARM code) | SHA-256 matches GitHub's digest |
| `addonsu-remove-14.1-arm-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only needed if LineageOS's su add-on was flashed |
| NetHunter generic **armhf** installer, minimal Kali | [kali.org NetHunter downloads](https://www.kali.org/get-kali/#kali-mobile) | SHA-256 from kali.org. To confirm: whether the current release still offers armhf, or an older one is needed |

## Steps

1. **Root with Magisk.** If LineageOS's su add-on was flashed, flash
   `addonsu-remove-14.1-arm-signed.zip` first. Then rename the Magisk APK to `.zip`, flash it in
   TWRP, boot, open the Magisk app and finish its setup.
2. **Boot Android once** and complete setup.
3. **Flash the generic armhf NetHunter installer** from recovery:

   ```sh
   adb push kali-nethunter-<version>-generic-armhf-kalifs-minimal.zip /sdcard/
   ```

4. **Reboot,** open the NetHunter app, grant root, and let it finish setting up the chroot.
5. **If the current release fails on Android 7.1,** step back to an older generic armhf
   release from Kali's archive.

## Checkpoint

- [ ] `su` works in a terminal
- [ ] NetHunter app opens and the Kali chroot starts
- [ ] KeX desktop connects
- [ ] USB Wi-Fi adapter appears over OTG (`iw dev`)

Next: [Phase 3: build LineageOS from source](phase-3-build-lineageos.md) (optional), or go
straight to [Phase 4](phase-4-nethunter-kernel.md).
