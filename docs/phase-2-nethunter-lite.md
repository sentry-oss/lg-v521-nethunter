# Phase 2: root and NetHunter Lite

**Result:** a usable NetHunter on LineageOS's own kernel: the Kali chroot, the NetHunter app,
KeX, and a USB Wi-Fi adapter. HID attacks and built-in injection need the custom kernel from
Phase 4.
**Needs:** Phase 1 done, and a working recovery.

## Files

| File | Source | Verify |
|---|---|---|
| Magisk APK | [Magisk GitHub releases](https://github.com/topjohnwu/Magisk/releases) | Official releases only; check the release notes support Android 7.1 |
| `addonsu-remove-14.1-arm64-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only needed if LineageOS's su add-on was flashed |
| `kali-nethunter-<version>-generic-arm64-kalifs-minimal.zip` | [kali.org NetHunter downloads](https://www.kali.org/get-kali/#kali-mobile) | SHA-256 from kali.org |

## Steps

1. **Root with Magisk.** If LineageOS's su add-on was flashed, flash
   `addonsu-remove-14.1-arm64-signed.zip` first. Then flash the Magisk APK in recovery (rename
   `.apk` to `.zip` if the release notes say to), boot, open the Magisk app and finish its setup.
2. **Boot Android once** and complete setup.
3. **Flash the generic NetHunter installer** from recovery:

   ```sh
   adb push kali-nethunter-<version>-generic-arm64-kalifs-minimal.zip /sdcard/
   ```

4. **Reboot,** open the NetHunter app, grant root, and let it finish setting up the chroot.
5. **If the current release fails on Android 7.1,** step back to an older generic arm64
   release from Kali's archive.

## Checkpoint

- [ ] `su` works in a terminal
- [ ] NetHunter app opens and the Kali chroot starts
- [ ] KeX desktop connects
- [ ] USB Wi-Fi adapter appears over OTG (`iw dev`)

Next: [Phase 3: build LineageOS from source](phase-3-build-lineageos.md) (optional), or go
straight to [Phase 4](phase-4-nethunter-kernel.md).
