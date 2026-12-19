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
| LG USB drivers | LG's support site ("LG Mobile Driver") |
| LGUP 1.14 and UPPERCUT 1.0.0.0 | Community mirrors only. There is no official download and no published hash, so scan the files and note their hashes. |
| recowvery binaries (32-bit) | `bash twrp/build-recowvery.sh` in the build distro ([twrp/](../twrp/README.md)) |
| TWRP image | `bash twrp/build-twrp.sh` |
| LineageOS 14.1 | `scripts/fetch.sh lineage` |

The 2017 guide's patched `LGUP_common.dll` and pre-rooted `.dz` downloads are dead links
(checked 2026-12-19). UPPERCUT replaces the model DLL: it starts LGUP with the tablet already
detected, and needs LGUP 1.14 installed in its default location.

## Steps

1. **Downgrade to V52120f.** Install the LG drivers and LGUP 1.14, then start `UPPERCUT.exe`.
   Power the tablet off, hold Volume Up and plug in USB to enter download mode. In LGUP choose
   **Refurbish**, select the KDZ and start. It can sit at 99 to 100% for a while; that is normal.
2. **Set up the downgraded system.** Skip through setup, enable Developer options, then turn on
   **USB debugging**. Check that `adb shell getprop ro.build.version.security_patch` shows a 2016
   date, and that `ro.boot.flash.locked` is still `0`. If the flash re-locked the bootloader,
   unlock it again ([Phase 1](phase-1-lineageos.md), step 5) before going on.
3. **Check the files recowvery replaces.**

   ```sh
   adb shell ls -l /system/bin/applypatch /system/bin/app_process* /system/bin/run-as \
                  /system/bin/install-recovery.sh /dev/block/bootdevice/by-name/recovery
   ```

   - Stock V521 firmware is 32-bit, so expect `app_process32` (or a single `app_process`).
     That is the file to replace in step 5.
   - recowvery overwrites files in place and **cannot make a file bigger**: a smaller
     replacement is padded, a larger one is cut off and will not run. Each stock file must be
     at least as large as its replacement (this project's build: `recowvery-applypatch`
     22,120 bytes, `recowvery-app_process32` 18,024, `recowvery-run-as` 18,020). `run-as` is
     the one most likely to be too small; stop and report it if so.
   - `install-recovery.sh` must exist: recowvery works through the service that runs it.
   - The last entry must be a link to a block device. That is the recovery partition step 6
     writes.
4. **Push the files** (see [getting the binaries to the tablet](#getting-the-binaries-to-the-tablet)):

   ```sh
   adb push dirtycow recowvery-applypatch recowvery-app_process32 recowvery-run-as /data/local/tmp/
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
   [device.md](device.md#button-combinations)). Booting stock Android first can let it restore
   the stock recovery. Then run the
   [TWRP hardware checklist](../twrp/README.md#hardware-checklist).
8. **Install LineageOS:** continue with [Phase 1](phase-1-lineageos.md) from step 7 (back up,
   Format Data, install). LineageOS also replaces the boot image recowvery modified.

## Getting the binaries to the tablet

Windows Defender removes `dirtycow` as soon as it is written to a Windows drive (detection
`Exploit:Linux/CVE-2016-5195`). That is expected for this tool, and it is why
`build-recowvery.sh` leaves its output in `~/recowvery-v521` inside WSL. Windows `adb` needs
the files on a Windows drive, so pick one:

- Add a Defender exclusion for one folder, copy the four binaries there, push them, then remove
  the exclusion.
- Run Linux `adb` inside WSL and attach the tablet's USB connection to WSL with
  [usbipd-win](https://github.com/dorssel/usbipd-win), so the files never touch a Windows drive.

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
