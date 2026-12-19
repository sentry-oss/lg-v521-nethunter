# TWRP for the LG G Pad X 8.0 (V521)

There has never been an official TWRP for the V521 (the LineageOS wiki's `dl.twrp.me/v521` link
is a 404), so this folder builds one from source.

**Status:** builds; **not yet tested on a tablet.** Treat the image as experimental until the
checklist below has been run on real hardware.

| Item | Choice |
|---|---|
| TWRP | 3.7.0_9, TeamWin `android-9.0` branch on the [`twrp-7.1` minimal manifest](https://github.com/minimal-manifest-twrp/platform_manifest_twrp_omni/tree/twrp-7.1) |
| Kernel | Prebuilt, from the LineageOS 14.1 (20181124) boot image; Linux 3.10 |
| Userspace | arm64, matching LineageOS 14.1 |
| Encryption | Not supported yet (`TW_INCLUDE_CRYPTO := false`) |

## Build

Inside the build distro from [Phase 0](../docs/build-host.md) (`wsl -d lineage-build`):

```bash
cd /mnt/d/LGXPAD                 # wherever you cloned this repository
scripts/fetch.sh lineage         # the kernel comes from this ROM
bash twrp/build-twrp.sh          # first run syncs ~6.5 GB of sources into ~/android/twrp
bash twrp/build-twrp.sh --no-sync   # later rebuilds
bash twrp/build-recowvery.sh     # 32-bit recowvery binaries for writing TWRP on V52120f
```

The image is written to `downloads/twrp-<version>-v521-<date>.img` with a `.sha256` beside it.
Before building, [`extract_kernel.py`](extract_kernel.py) checks that the ROM's boot image
header (base, page size, offsets, command line) matches
[`BoardConfig.mk`](device/lge/v521/BoardConfig.mk). The build refuses an image larger than
32 MiB, the size of the V521's recovery partition.

[`build-recowvery.sh`](build-recowvery.sh) reuses the same tree to build the four recowvery
binaries that [install the image](../docs/install-twrp-recowvery.md). It pins the upstream
sources to the commits this project tested, builds them for 32-bit ARM (stock V521 firmware is
32-bit, while this tree's primary arch is arm64), trims the build metadata the loader never reads
with [`sstrip_elf.py`](sstrip_elf.py) so each fits in the stock file it replaces, checks each
result with `file`, and leaves them with a `SHA256SUMS` in `~/recowvery-v521` inside WSL. They stay there because Windows Defender
removes `dirtycow` from Windows drives.

## Where the values come from

| File | Source |
|---|---|
| [`BoardConfig.mk`](device/lge/v521/BoardConfig.mk) | LineageOS [`android_device_lge_v521`](https://github.com/LineageOS/android_device_lge_v521/tree/cm-14.1) (`cm-14.1`) and the LineageOS 14.1 boot image header |
| [`recovery.fstab`](device/lge/v521/recovery.fstab) | LineageOS `fstab.qcom`, cross-checked with the stock recovery fstab in [TwrpBuilder's tree](https://github.com/TwrpBuilder/android_device_lge_v521) |
| [`omni_v521.mk`](device/lge/v521/omni_v521.mk) | Device name `v521`, which the LineageOS 14.1 installer accepts (it also accepts `b3`) |

## Test it safely

Testing needs an **unlocked bootloader** ([Phase 1](../docs/phase-1-lineageos.md)).

> [!WARNING]
> **`fastboot boot` and `fastboot flash` do not work on this tablet:** the unlocked bootloader
> answers `unknown command` to both (tested on V52120n, 2026-12-19; nothing is written), and
> research found no V521 firmware that accepted them
> ([recovery install research](../docs/recovery-install-research.md)). So the image cannot be
> test-booted. It is written from inside Android with recowvery instead, after a downgrade to
> V52120f that erases the tablet: see
> [Installing TWRP with recowvery](../docs/install-twrp-recowvery.md). Run the checklist below
> once it boots.

### Hardware checklist

- [ ] Boots to the TWRP home screen
- [ ] Colours look right (if red and blue are swapped, change `TARGET_RECOVERY_PIXEL_FORMAT`)
- [ ] Touch works across the whole screen
- [ ] Brightness slider changes the backlight
- [ ] `adb devices` shows the tablet in recovery
- [ ] System, Cache and Data mount (Data only after it has been formatted, since crypto is off)
- [ ] Backup of Boot, Recovery, EFS and Persist completes, and is copied off the tablet
- [ ] microSD card and USB OTG storage mount
- [ ] `adb sideload` and installing a zip from storage both work
- [ ] LineageOS 14.1 installs and boots afterwards

Report results (pass or fail, with the TWRP log **after** running it through
`python tools/pii_scan.py`) so the status above can be updated.

## Known gaps

- **No decryption.** A stock ROM encrypts `/data`. Without crypto support TWRP cannot read it, so
  back up what you need before unlocking (unlocking wipes it anyway), then format Data in TWRP.
- **Display settings are educated guesses** for an msm8952 panel: pixel format `RGBX_8888`,
  backlight at `/sys/class/leds/lcd-backlight/brightness` (TWRP auto-detects if that is wrong).
- **Stock `/data` is encrypted** (`ro.crypto.state=encrypted`, block encryption, confirmed on a
  V521 on 7.0), so Format Data is required before LineageOS goes on.

Confirmed on a real V521: the recovery partition is 32 MiB (the build's limit), and the
`modemst1`, `modemst2`, `fsg`, `fsc`, `persist`, `misc` and `encrypt` partitions that
`recovery.fstab` uses all exist.
