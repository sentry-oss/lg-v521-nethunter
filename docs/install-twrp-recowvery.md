# Installing TWRP with recowvery

**Status:** not yet tested on a tablet. These steps combine the 2017 V521 guides with the
[recowvery README](https://github.com/jcadduono/android_external_dirtycow#readme), adapted to this
project's 32-bit build. Record what happens in the [checklist](#checklist) at the end.

## Why this route

The V521's bootloader is unlocked, but it answers `unknown command` to `fastboot flash` and
`fastboot boot` ([research](recovery-install-research.md)), so TWRP has to be written from inside
Android. recowvery does that on firmware that still has the Dirty COW kernel bug
(CVE-2016-5195):

- XDA users report that **V52120g fixed the bug**, so V52120n, the last update, cannot use it.
- LGUP can downgrade a V521 **back to V52120f, and no further**.
- So V52120f is the one firmware that is both reachable and still has the bug. Its KDZ is pinned
  in this repository as `firmware-stock`.

> [!WARNING]
> The downgrade erases the tablet. Copy off anything you want to keep first.

## Before you start

| Check | Command | Must be |
|---|---|---|
| Bootloader unlocked | `adb shell getprop ro.boot.flash.locked` | `0` |
| Anti-rollback index | `adb shell getprop ro.lge.swversion_arb` | `ARB01`. V52120f is ARB01, and a V52120n tablet reported ARB01 (checked 2026-12-19), so the downgrade does not cross an index. **If yours is higher, stop:** flashing firmware below a raised index can hard-brick the tablet. |
| Battery | | 60% or more, and not swollen |

## Files

| File | How to get it |
|---|---|
| `V52120f_00_1209.kdz` | `scripts/fetch.sh firmware-stock` (SHA-256 pinned) |
| LG USB driver, LGUP 1.14, UPPERCUT, patched common DLL | `scripts/fetch.sh lg-driver lgup uppercut lgup-dll-patched` (SHA-256 pinned; how each was checked is in [LG flashing tools](downloads.md#lg-flashing-tools)) |
| The V521's LGUP model DLL | Inside the KDZ: `python3 unkdz.py -f V52120f_00_1209.kdz -x` with [kdztools](https://github.com/ehem/kdztools) writes `LGUP_c.dll` (LG-signed, version 1.0.28.11) |
| usbipd-win | [GitHub releases](https://github.com/dorssel/usbipd-win/releases) or `winget install dorssel.usbipd-win` |
| recowvery binaries (32-bit) | `bash twrp/build-recowvery.sh` in the build distro ([twrp/](../twrp/README.md)) |
| TWRP image | `bash twrp/build-twrp.sh` |
| LineageOS 14.1 | `scripts/fetch.sh lineage` |

The 2017 guide's own `LGUP_common.dll` and pre-rooted `.dz` downloads are dead links (checked
2026-12-19). UPPERCUT starts LGUP with the device detected and no model DLL, but its readme
does not list the V521's MSM8952, so it may not recognise the tablet. The fallback is the
V521's own model DLL: the KDZ carries `LGUP_c.dll`, validly signed by LG. Installed as
`LGUP_common.dll`, it is what the 2017 guide used, taken from the verified KDZ instead of its
dead link. The pinned `lgup-dll-patched` package (a modified V20 DLL whose signature no longer
matches) is a last resort.

## Steps

1. **Downgrade to V52120f.** Install the LG driver and LGUP 1.14 (both need administrator
   rights). Power the tablet off, hold Volume Up and plug in USB to enter download mode; Device
   Manager should list an LG serial port under **Ports (COM & LPT)**. Start `UPPERCUT.exe`.
   - If LGUP shows the tablet, choose **Refurbish**, select the KDZ and start. It can sit at
     99 to 100% for a while; that is normal.
   - If LGUP shows an unknown model, close it, copy the KDZ's `LGUP_c.dll` to
     `C:\Program Files (x86)\LG Electronics\LGUP\model\common\LGUP_common.dll` (create the
     `common` folder if needed), start `LGUP.exe` directly, and continue as above. Only if that
     fails too, try `LGUP_common.dll` from the `lgup-dll-patched` zip instead. Leave LGUP's own
     `LGUP.exe` in place either way.
2. **Set up the downgraded system.** Skip through setup, enable Developer options, then turn on
   **USB debugging**. Check that `adb shell getprop ro.build.version.security_patch` shows a 2016
   date, and that `ro.boot.flash.locked` is still `0`. If the flash re-locked the bootloader,
   unlock it again ([Phase 1](phase-1-lineageos.md), step 5) before going on.
3. **Check the files recowvery replaces.**

   ```sh
   adb shell ls -l /system/bin/applypatch /system/bin/app_process* /system/bin/run-as \
                  /system/bin/install-recovery.sh /dev/block/bootdevice/by-name/recovery
   ```

   - Stock V521 firmware is 32-bit: `app_process` is a link to `app_process32`, and there is no
     `app_process64`. `app_process32` is the file to replace in step 5.
   - recowvery overwrites files in place and **cannot make a file bigger**: a smaller
     replacement is padded, a larger one is cut off and will not run. Each stock file must be
     at least as large as its replacement. `build-recowvery.sh` trims the replacements to the
     bytes the loader uses (`recowvery-applypatch` 20,480 bytes, `recowvery-app_process32`
     16,384, `recowvery-run-as` 16,384); untrimmed, `recowvery-run-as` was 76 bytes too large.
     V52120f's system image (read from the KDZ) and a V52120n tablet both have `applypatch`
     152,196 bytes, `app_process32` 22,040 and `run-as` 17,944, so all three fit. Stop and
     report it if the tablet shows anything different.
   - `install-recovery.sh` must exist: recowvery works through the service that runs it. The
     shell user cannot read it, so `ls` reports `Permission denied` when it exists and
     `No such file` when it does not.
   - The last entry must be a link to a block device (`/dev/block/mmcblk0p18` on a V52120n
     tablet). That is the recovery partition step 6 writes.
4. **Push the files** from WSL, with the tablet attached as described in
   [getting the binaries to the tablet](#getting-the-binaries-to-the-tablet). From this
   repository's folder in the build distro:

   ```sh
   adb push ~/recowvery-v521/dirtycow ~/recowvery-v521/recowvery-* /data/local/tmp/
   adb push downloads/twrp-<version>-v521-<date>.img /sdcard/twrp.img
   ```

5. **Run recowvery** as its [README](https://github.com/jcadduono/android_external_dirtycow#running)
   describes, using the 32-bit file names: where the README says `app_process64`, use
   `/system/bin/app_process32` and `recowvery-app_process32`. It ends with a root shell from
   `run-as su`.
6. **Write TWRP** from that root shell. This is the one step that can damage the tablet if the
   target is wrong, so compare it with step 3 first:

   ```sh
   dd if=/sdcard/twrp.img of=/dev/block/bootdevice/by-name/recovery
   ```

7. **Boot straight into TWRP** (`reboot recovery`, or the button combination in
   [device.md](device.md#button-combinations)). Do not boot stock Android first: on every boot,
   its `flash_recovery` service runs `install-recovery.sh`, which compares the recovery partition
   with LG's stock image and rewrites it if they differ (checked in V52120f). Then run the
   [TWRP hardware checklist](../twrp/README.md#hardware-checklist).
8. **Install LineageOS:** continue with [Phase 1](phase-1-lineageos.md) from step 7 (back up,
   Format Data, install). LineageOS also replaces the boot image recowvery modified.

## Getting the binaries to the tablet

Windows Defender removes `dirtycow` as soon as it is written to a Windows drive (detection
`Exploit:Linux/CVE-2016-5195`). That is expected for this tool, and it is why
`build-recowvery.sh` leaves its output in `~/recowvery-v521` inside WSL. Push from there with
Linux `adb`, after handing the tablet's USB connection to WSL with
[usbipd-win](https://github.com/dorssel/usbipd-win), so the files never touch a Windows drive:

1. In the build distro, once: `sudo apt install adb`.
2. Stop any Windows `adb` server (`adb kill-server` with Windows platform-tools). It holds the
   tablet's debugging interface, and attaching then fails with `Device busy`.
3. Share the tablet, from an administrator PowerShell, while it is connected. Its USB ID depends
   on the mode picked from its USB notification, and binding by ID survives replugging:

   | Tablet USB mode | ID |
   |---|---|
   | Charging, with USB debugging on | `1004:61f9` |
   | File transfer | `1004:633e` |

   ```powershell
   usbipd list                          # find the tablet's ID and bus ID
   usbipd bind --hardware-id 1004:61f9  # bind each ID while the tablet shows it
   ```

   After a USB reset (a driver install, a replug, an attach) the tablet can fall back to a
   charge-only state that Windows does not see at all. Pick a mode from its USB notification
   again.
4. Attach it to WSL (no administrator rights needed), then check it in the distro:

   ```powershell
   usbipd attach --wsl --busid <busid> --auto-attach
   ```

   ```sh
   sudo adb devices -l
   ```

   Attaching resets the tablet's USB connection, and it may come back under its other ID. If
   the first attach fails with `Device in error state`, run it again. Accept the
   **Allow USB debugging?** prompt on the tablet; it only appears on an unlocked screen.

`--auto-attach` re-attaches the tablet after each reboot, which recowvery needs. While it is
attached, Windows cannot see it, so stop it (Ctrl+C, then `usbipd detach --busid <busid>`)
before using LGUP, and check that `usbipd list` no longer shows it as attached.

If you would rather not use usbipd, add a Windows Defender exclusion for one folder, copy the
four binaries there, push them with Windows `adb`, then remove the exclusion.

## If it goes wrong

- recowvery stops partway, a replaced file was too large, or the tablet will not boot: enter
  download mode and flash the V52120f KDZ again with LGUP **Refurbish**.
- `dd` wrote the wrong partition: the same, since the KDZ rewrites the partitions it carries.

More fallbacks are in [recovery.md](recovery.md).

## Checklist

- [ ] Anti-rollback index read before downgrading (`ARB01`)
- [ ] V52120f installed with LGUP, and the bootloader is still unlocked
- [ ] `app_process32` (or `app_process`), `install-recovery.sh` and the recovery partition exist
- [ ] Stock `applypatch`, `app_process32` and `run-as` are each at least as large as their
      replacements
- [ ] recowvery finished, and `run-as su` gives a root shell
- [ ] TWRP is written and boots
- [ ] LineageOS 14.1 is installed
