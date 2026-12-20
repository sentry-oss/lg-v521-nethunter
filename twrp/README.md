# TWRP for the LG G Pad X 8.0 (V521)

There has never been an official TWRP for the V521 (the LineageOS wiki's `dl.twrp.me/v521` link
is a 404), so this folder builds one from source.

**Status: works on a real V521** (2026-12-19). It booted, drove the display and touchscreen, gave
adb, formatted Data and installed LineageOS 14.1, which then booted. See the
[hardware checklist](#hardware-checklist) for what was and was not tested.

| Item | Choice |
|---|---|
| TWRP | 3.7.0_9, TeamWin `android-9.0` branch on the [`twrp-7.1` minimal manifest](https://github.com/minimal-manifest-twrp/platform_manifest_twrp_omni/tree/twrp-7.1) |
| Kernel | LG's own V52120f kernel (32-bit zImage), taken from the stock recovery image in the V52120f KDZ |
| Userspace | **32-bit ARM** (`armv7-a-neon`, `cortex-a53`) |
| Boot layout | LG's: command line `androidboot.hardware=b3 …`, ramdisk 32 MiB above the base |
| Encryption | Not supported (`TW_INCLUDE_CRYPTO := false`); Format Data removes stock encryption |

## Build

Inside the build distro from [Phase 0](../docs/build-host.md) (`wsl -d lineage-build`), which
also needs `python2` for kdztools (`sudo apt install python`):

```bash
cd /mnt/d/LGXPAD                    # wherever you cloned this repository
scripts/fetch.sh firmware-stock     # the V52120f KDZ: the kernel comes from its stock recovery
bash twrp/build-twrp.sh             # first run syncs ~6.5 GB of sources into ~/android/twrp
bash twrp/build-twrp.sh --no-sync   # later rebuilds
bash twrp/build-recowvery.sh        # 32-bit recowvery binaries for writing TWRP on V52120f
```

The image is written to `downloads/twrp-<version>-v521-<date>.img` with a `.sha256` beside it. The
build runs in UTC and regenerates its build properties each time, so `ro.build.date` never records
the build machine's time zone. A prebuilt image is in the project's GitHub Release (fetch id
`twrp-v521`, [quick path](../docs/quick-path.md)).
[`build-twrp.sh`](build-twrp.sh) checks out [kdztools](https://github.com/ehem/kdztools) at a
pinned commit, applies [one small patch](../patches/kdztools-undz-pad-warning.patch) so it can read
this KDZ, and unpacks only the stock recovery image. [`extract_kernel.py`](extract_kernel.py) then
refuses to continue unless that image's header (base, page size, offsets, command line) matches
[`BoardConfig.mk`](device/lge/v521/BoardConfig.mk), the kernel is a 32-bit ARM zImage, and its MD5
is the tested kernel's. After the build, the script refuses an image over 32 MiB (the recovery
partition) or a ramdisk whose `/init` is not 32-bit ARM.

[`build-recowvery.sh`](build-recowvery.sh) reuses the same tree to build the four recowvery
binaries that [install the image](../docs/install-twrp-recowvery.md). It pins the upstream
sources to the commits this project tested, builds them for 32-bit ARM, trims the build metadata
the loader never reads with [`sstrip_elf.py`](sstrip_elf.py) so each fits in the stock file it
replaces, checks each result with `file`, and leaves them with a `SHA256SUMS` in
`~/recowvery-v521` inside WSL. They stay there because Windows Defender removes `dirtycow` from
Windows drives.

## Install

The bootloader refuses `fastboot flash` and `fastboot boot`, so TWRP is written from inside
Android with recowvery after a downgrade to V52120f:
[Installing TWRP with recowvery](../docs/install-twrp-recowvery.md). The scripts that did it are in
[`flash/`](flash): [`install-twrp.sh`](flash/install-twrp.sh) drives the whole sequence over adb,
with a check before every write.

## Getting into TWRP with the keys

With Android running, `adb reboot recovery` is the simple way. When Android does not boot (for
example after a kernel test), the only key route on the V521 goes through LG's reset screen:

1. Power off (hold **Power** about 10 seconds), then hold **Volume Down + Power**.
2. When the LG logo appears, let go of **Power** for about a second, then press it again. Keep
   Volume Down held. (Holding both straight through lands in fastboot instead, which cannot start
   recovery on this bootloader.)
3. On the white **Factory data reset** screen, choose **Yes**, then **Yes**.

**On this tablet that screen really asks for a wipe.** After the second Yes, LG's V52120f bootloader
writes `recovery\n--wipe_data` into the `misc` partition, then starts recovery. Stock recovery wipes;
so does a TWRP built without the flag below: it wiped `/data` (internal storage was kept) on our
tablet on 2026-12-20. This project's TWRP is built with `TW_IGNORE_MISC_WIPE_DATA := true`, so it
logs `Bootloader arg "--wipe_data" ignored` and opens normally.

## Where the values come from

| File | Source |
|---|---|
| [`BoardConfig.mk`](device/lge/v521/BoardConfig.mk) | Kernel, command line and offsets: LG's V52120f stock recovery image. Platform and partitions: LineageOS [`android_device_lge_v521`](https://github.com/LineageOS/android_device_lge_v521/tree/cm-14.1) (`cm-14.1`), with boot and recovery sizes measured on a V521 |
| [`recovery.fstab`](device/lge/v521/recovery.fstab) | LineageOS `fstab.qcom`, cross-checked with the stock recovery fstab in [TwrpBuilder's tree](https://github.com/TwrpBuilder/android_device_lge_v521) |
| [`omni_v521.mk`](device/lge/v521/omni_v521.mk) | Device name `v521`, which the LineageOS 14.1 installer accepts (it also accepts `b3`) |

## Hardware checklist

Run on a V521 on V52120f, 2026-12-19:

- [x] Boots to the TWRP home screen
- [x] Colours look right (`RGBX_8888`; TWRP logs fbdev graphics)
- [x] Touch works (swipe actions and buttons)
- [ ] Brightness slider: not tried; TWRP finds the backlight at the configured path and sets it
- [x] `adb devices` shows the tablet in recovery (USB ID `18d1:4ee2`; Windows `adb` works)
- [x] System and Cache mount; Data mounts after Format Data
- [ ] TWRP Backup: not tried. The device-unique partitions were copied raw over adb instead (see
      the install guide)
- [x] microSD mounts (exFAT, through TWRP's `exfat-fuse`); [ ] USB OTG: not tried
- [x] Installing a zip from storage works (`twrp install`); [ ] `adb sideload`: not tried
- [x] LineageOS 14.1 installs and boots afterwards
- [x] Ignores the bootloader's wipe request (2026-12-20): with `recovery\n--wipe_data` in `misc`,
      exactly as LG's reset screen leaves it, TWRP logged `ignored because TWRP was compiled with
      TW_IGNORE_MISC_WIPE_DATA`, ran no commands, and a test file in `/data` survived. (Reboot with
      the shell's `reboot recovery` to test this: TWRP's own reboot clears `misc` first.)
- [x] Writing `boot` over adb works: a kernel test and the restore after it, with
      [`kernel/flash_boot.sh`](../kernel/flash_boot.sh)

Report further results (pass or fail, with the TWRP log **after** running it through
`python tools/pii_scan.py`) so this list can be completed.

## What went wrong on the way

Recorded so nobody repeats it. The first images were built for arm64, copied from the 64-bit block
of LineageOS's `BoardConfig.mk`. But every V521 kernel, stock and LineageOS's, is a **32-bit ARM
zImage**, so TWRP's `/init` could not run:

| Image | What happened |
|---|---|
| arm64 TWRP, LineageOS kernel | Black screen; only the kernel's default USB port appeared; the kernel hung |
| arm64 TWRP, LG kernel | `Kernel panic - not syncing: No init found.`, then a reboot into Android |
| **32-bit TWRP, LG kernel** | **Works** |
| Same TWRP, opened from LG's Factory data reset screen | Wiped `/data` on start: the bootloader had written `--wipe_data` to `misc`. Fixed with `TW_IGNORE_MISC_WIPE_DATA := true` |

The kernel log of the failed boot came from `/sys/fs/pstore/console-ramoops-0`, readable once the
normal boot was made permissive (`install-twrp.sh --permissive-boot`).

## Known gaps

- **No decryption.** Stock 7.0 encrypts `/data` (block encryption), so Format Data is required
  before LineageOS goes on. Copy off anything you need before the downgrade.
- **Not yet tried:** brightness slider, TWRP Backup and Restore, USB OTG, `adb sideload`.

Confirmed on a real V521: boot and recovery are 32 MiB each, and the `modemst1`, `modemst2`,
`fsg`, `fsc`, `persist`, `misc` and `encrypt` partitions that `recovery.fstab` uses all exist.
