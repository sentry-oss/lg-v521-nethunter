# Installing TWRP with recowvery

> **recowvery** is not a typo for "recovery": it is the name of jcadduono's tool, a play on
> *recovery* and Dirty **COW**, the kernel bug it uses.

**Status: worked on a V521** (2026-12-19): downgrade to V52120f, TWRP written with recowvery,
then LineageOS 14.1 installed and booted. The steps below are what was run, with the problems hit
on the way and their fixes. They build on the 2017 V521 guides and the
[recowvery README](https://github.com/jcadduono/android_external_dirtycow#readme), adapted to this
project's 32-bit builds.

## Why this route

The V521's bootloader is unlocked, but it answers `unknown command` to `fastboot flash` and
`fastboot boot` ([research](recovery-install-research.md)), so TWRP has to be written from inside
Android. recowvery does that on firmware that still has the Dirty COW kernel bug
(CVE-2016-5195):

- XDA users report that **V52120g fixed the bug**, so V52120n, the last update, cannot use it.
- LGUP can downgrade a V521 **back to V52120f, and no further**.
- So V52120f is the one firmware that is both reachable and still has the bug (confirmed on a
  tablet). Its KDZ is pinned in this repository as `firmware-stock`.

> [!WARNING]
> Everything on the tablet is erased by the end (Format Data). Copy off anything you want first.

## Before you start

| Check | Command | Must be |
|---|---|---|
| Bootloader unlocked | `adb shell getprop ro.boot.flash.locked` | `0` |
| Anti-rollback index | `adb shell getprop ro.lge.swversion_arb` | `ARB01`. V52120f is ARB01 (its own `build.prop` says so), and so is V52120n, so the downgrade does not cross an index. **If yours is higher, stop:** flashing firmware below a raised index can hard-brick the tablet. |
| Battery | | 60% or more, and not swollen |

## Files

| File | How to get it |
|---|---|
| `V52120f_00_1209.kdz` | `scripts/fetch.sh firmware-stock` (SHA-256 pinned) |
| LG USB driver, LGUP 1.14, UPPERCUT, patched common DLL | `scripts/fetch.sh lg-driver lgup uppercut lgup-dll-patched` (SHA-256 pinned; how each was checked is in [LG flashing tools](downloads.md#lg-flashing-tools)) |
| usbipd-win | [GitHub releases](https://github.com/dorssel/usbipd-win/releases) or `winget install dorssel.usbipd-win` |
| recowvery binaries (32-bit) | `bash twrp/build-recowvery.sh` in the build distro ([twrp/](../twrp/README.md)) |
| TWRP image | `bash twrp/build-twrp.sh` (needs the KDZ: the kernel comes from its stock recovery) |
| LineageOS 14.1 | `scripts/fetch.sh lineage` |
| Flash scripts | [`twrp/flash/`](../twrp/flash) in this repository |

## Steps

### 1. Downgrade to V52120f with LGUP

1. Install the LG driver and LGUP 1.14 (both need administrator rights).
2. Power the tablet off, **hold Volume Up and plug in USB**. It shows a **Firmware Update** screen
   (download mode, USB ID `1004:633a`).
3. In Device Manager the tablet needs an LG serial port under **Ports (COM & LPT)**. If instead it
   shows **LGE Android Phone** with an error and no COM port, run `pnputil /scan-devices` in an
   administrator PowerShell; LG's driver then binds and **LGE AndroidNet USB Serial Port (COMx)**
   appears.
4. Start `UPPERCUT.exe`. LGUP opens with **LG-V521** on that COM port. (UPPERCUT's readme does not
   list the V521's chip, but it detected it. If yours shows an unknown model, copy `LGUP_c.dll`
   from the KDZ, extracted with kdztools' `unkdz.py -x`, to
   `C:\Program Files (x86)\LG Electronics\LGUP\model\common\LGUP_common.dll` and start `LGUP.exe`.)
5. Select **UPGRADE** and the KDZ, then Start. **REFURBISH does not work with this KDZ:** LGUP
   stops at 4% with `0x2000 … kdz file does NOT support "REFURBISH" process`, before writing
   anything. UPGRADE took about 4 minutes. It keeps user data, and the bootloader stays unlocked.

### 2. Prepare the downgraded tablet

- **Turn Wi-Fi off, and remove any SIM.** UPGRADE keeps Wi-Fi settings, so the tablet reconnects,
  and the system updater would offer V52120n again, which would undo the downgrade.
- Turn on **USB debugging**, then check: `ro.lge.swversion` is `V52120f`, the security patch is
  `2016-12-01`, `ro.boot.flash.locked` is `0`, `ro.lge.swversion_arb` is `ARB01`.

### 3. Check the files recowvery replaces

```sh
adb shell ls -l /system/bin/applypatch /system/bin/app_process* /system/bin/run-as \
               /system/bin/install-recovery.sh /dev/block/bootdevice/by-name/recovery
```

- Stock V521 firmware is 32-bit: `app_process` is a link to `app_process32`, and there is no
  `app_process64`. `app_process32` is the file recowvery replaces.
- recowvery overwrites files in place and **cannot make a file bigger**. `build-recowvery.sh` trims
  its binaries to fit (`recowvery-applypatch` 20,480 bytes, `recowvery-app_process32` 16,384,
  `recowvery-run-as` 16,384; untrimmed, `recowvery-run-as` was 76 bytes too large). V52120f has
  `applypatch` 152,196 bytes, `app_process32` 22,040 and `run-as` 17,944, so all three fit.
- `install-recovery.sh` must exist. The shell user cannot read it, so `ls` reports
  `Permission denied` when it exists and `No such file` when it does not.
- The recovery link must point to a block device (`/dev/block/mmcblk0p18`).

### 4. Write TWRP

Attach the tablet to Linux adb ([below](#getting-the-binaries-to-the-tablet)), then from this
repository's folder in the build distro:

```sh
sudo bash twrp/flash/install-twrp.sh downloads/twrp-<version>-v521-<date>.img
```

[`install-twrp.sh`](../twrp/flash/install-twrp.sh) runs recowvery's stages and checks each one,
stopping at the first failure:

1. It swaps `applypatch`, then `app_process32`, in memory. **Android's UI restarts and sits on the
   T-Mobile screen**; that is expected. The stock `flash_recovery` service then runs recowvery's
   `applypatch`, which writes a modified copy of the boot image (SELinux permissive) to the
   recovery partition. The script waits for recowvery's "flashed … successfully" log line.
2. It reboots into that image and requires SELinux to report `Permissive`.
3. It swaps `run-as` for a root shell and checks `uid 0`.
4. [`flash_twrp.sh`](../twrp/flash/flash_twrp.sh) writes TWRP to the recovery partition, reads it
   back, and the script reboots straight into TWRP only if the MD5 matches.

Things that matter if you do it by hand:

- recowvery's root keeps only the two capabilities `run-as` carries, so it **cannot override file
  permissions**: keep the image in `/data/local/tmp` (world-readable), not on `/sdcard`.
- Stock `install-recovery.sh` restores LG's recovery on **every normal boot**, including the
  permissive boot from step 2. Write TWRP after the `flash_recovery` service has finished, and boot
  straight into TWRP afterwards.
- If TWRP does not come up, `--permissive-boot` also writes the permissive image to the boot
  partition (after checking the boot partition against LG's own SHA-1 for the stock 20f boot, and
  saving a copy). Every normal boot is then permissive, so the script skips stages 1 and 2 on the
  next try, and the failed boot's kernel log can be read from `/sys/fs/pstore/console-ramoops-0`.
  That is how the arm64 TWRP's `No init found` panic was found.

### 5. In TWRP

TWRP asks whether to keep System read-only: **Swipe to Allow Modifications** (the system partition
is replaced by LineageOS anyway). TWRP shows up as USB ID `18d1:4ee2`, and Windows `adb` works
directly; there is nothing for Defender to object to any more.

Back up the device-unique partitions first. EFS (`modemst1`, `modemst2`, `fsg`, `fsc`) holds the
IMEI, so keep the copies **off the tablet and outside this repository**:

```sh
for p in modemst1 modemst2 fsg fsc persist devinfo laf misc; do
  adb exec-out "dd if=/dev/block/bootdevice/by-name/$p 2>/dev/null" > $p.img
done
md5sum *.img     # compare with: adb shell md5sum /dev/block/bootdevice/by-name/<partition>
```

### 6. Install LineageOS 14.1

```sh
adb shell twrp format data          # removes stock encryption; /data becomes plain ext4
adb shell twrp wipe system
adb shell twrp wipe cache
adb shell twrp wipe dalvik
adb push lineage-14.1-20181124-nightly-v521-signed.zip /external_sd/
adb shell md5sum /external_sd/lineage-14.1-20181124-nightly-v521-signed.zip   # compare first
adb shell twrp install /external_sd/lineage-14.1-20181124-nightly-v521-signed.zip
adb reboot
```

The installer accepts device `v521` or `b3`, was built against exactly V52120f, and took
30 seconds. It also replaces the boot partition. The first boot takes several minutes. LineageOS
leaves TWRP in place (its "Update recovery" developer option is off by default).

> [!TIP]
> Running Windows `adb` from Git Bash? Set `MSYS_NO_PATHCONV=1` first: Git Bash otherwise
> rewrites device paths such as `/external_sd/…` into Windows paths.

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
   | Download mode (not needed in WSL; leave it unbound) | `1004:633a` |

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

- recowvery stops partway, or the tablet will not boot: enter download mode and flash the V52120f
  KDZ again with LGUP **UPGRADE**.
- `dd` wrote the wrong partition: the same, since the KDZ rewrites the partitions it carries.
- After `--permissive-boot`, the stock boot can also be restored from the copy the script saves
  (`dd` it back to the boot partition from TWRP).

More fallbacks are in [recovery.md](recovery.md).

## Checklist

Results on a V521, 2026-12-19:

- [x] Anti-rollback index read before downgrading (`ARB01`)
- [x] V52120f installed with LGUP UPGRADE, and the bootloader is still unlocked
- [x] `app_process32`, `install-recovery.sh` and the recovery partition exist
- [x] Stock `applypatch`, `app_process32` and `run-as` are each at least as large as their
      replacements
- [x] recowvery finished, and `run-as` gives a root shell
- [x] TWRP is written and boots
- [x] LineageOS 14.1 is installed and boots
