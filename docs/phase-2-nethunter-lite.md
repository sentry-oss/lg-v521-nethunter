# Phase 2: root and NetHunter Lite

**Result:** a usable NetHunter on LineageOS's own kernel: the Kali chroot, the NetHunter app,
KeX, and a USB Wi-Fi adapter. HID attacks and built-in injection need the custom kernel from
Phase 4.
**Needs:** Phase 1 done, and a working recovery (this repository's TWRP).
**Status:** on a V521 (2026-12-19): rooted with Magisk 25.2, and NetHunter 2026.3 (Lite, armhf)
runs its Kali chroot. KeX and a USB Wi-Fi adapter are still to be tested.

> [!IMPORTANT]
> LineageOS 14.1 on the V521 is **32-bit** (`armeabi-v7a`, 32-bit kernel), so every download
> below must be the 32-bit (`arm` / `armhf`) variant. arm64 builds will not run.

## Files

| File | Source | Verify |
|---|---|---|
| Magisk **v25.2** APK | `scripts/fetch.sh magisk-v25.2` (pinned; ships 32-bit ARM code). Not v31.1: its boot tool cannot unpack this tablet's 32-bit zImage | Same signing certificate as the digest-checked v31.1 ([details](downloads.md#pinned-files)) |
| `addonsu-remove-14.1-arm-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only needed if LineageOS's su add-on was flashed |
| `kali-nethunter-2026.3-generic-armhf-minimal.zip` (303 MiB) | `scripts/fetch.sh nethunter-armhf` (pinned) | SHA-256 matches Kali's sums on two Kali hosts and the hash on [kali.org](https://www.kali.org/get-kali/#kali-mobile) |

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
   - Use the Magisk app to change permissions. `magisk --sqlite "PRAGMA …"` stopped Magisk 25.2's
     daemon until the next reboot.
2. **Set Magisk's prompt timeout to 60 seconds** (Magisk → Settings → Request Timeout). The
   default 10 seconds is easy to miss, and a missed prompt is saved as a permanent deny; undo one
   in Magisk → Superuser.
3. **Install NetHunter as a Magisk module**, Kali's recommended method (`/system` stays
   untouched):

   ```sh
   scripts/fetch.sh nethunter-armhf
   adb push downloads/kali-nethunter-2026.3-generic-armhf-minimal.zip /sdcard/Download/
   adb shell su -c "magisk --install-module /sdcard/Download/kali-nethunter-2026.3-generic-armhf-minimal.zip"
   adb reboot
   ```

   It installs the NetHunter app, Terminal, KeX, Store and BusyBox, and unpacks a 32-bit Kali to
   `/data/local/nhsystem/kali-armhf` (about 2.5 minutes, 757 MB). `No kernel found. Skipping` is
   expected: this is NetHunter Lite; the kernel comes in Phase 4.
4. **First run.** Connect Wi-Fi and check the date is right (a fresh LineageOS can start in 2018,
   which breaks HTTPS). Update NetHunter from the NetHunter Store, open the NetHunter app and grant
   root.
5. **Point the app at the 32-bit Kali, if needed.** On the first install, NetHunter 2026.3 assumed
   arm64 on this 64-bit-capable chip, looked in `/data/local/nhsystem/kali-arm64` and showed "Not
   yet installed!" (on a reinstall on 2026-12-20 it chose `kali-armhf` by itself). If Kali Chroot
   Manager shows `kali-arm64`, do not let it download a chroot: an arm64 Kali cannot run here.
   Instead:

   ```sh
   adb push nethunter/fix_chroot_arch.sh /data/local/tmp/
   adb shell su -c "sh /data/local/tmp/fix_chroot_arch.sh"
   ```

   [`fix_chroot_arch.sh`](../nethunter/fix_chroot_arch.sh) closes the app and changes its two
   chroot settings to `kali-armhf`. Reopen NetHunter → Kali Chroot Manager → **Start**: it shows
   `Running!` with proc, sys, dev, dev/pts, system and sdcard mounted.

## Checkpoint

- [x] `su` works (`uid=0(root) … context=u:r:magisk:s0`, SELinux still enforcing; 2026-12-19)
- [x] NetHunter app opens and the Kali chroot starts (NetHunter 2026.3, Kali Rolling armhf;
      networking works inside the chroot)
- [ ] KeX desktop connects
- [x] USB Wi-Fi adapter: needs the Phase 4 kernel's drivers; a Netgear A6100 works in the
      full-size top port (2026-12-20)

**SELinux:** Android boots enforcing; once NetHunter is set up, it switches to permissive about
35 seconds after boot (kernel log: `enforcing=0 old_enforcing=1`, seen 2026-12-20). That comes
from NetHunter's own start-up, not from this project's kernel or module.

Next: [Phase 3: build LineageOS from source](phase-3-build-lineageos.md) (optional), or go
straight to [Phase 4](phase-4-nethunter-kernel.md).
