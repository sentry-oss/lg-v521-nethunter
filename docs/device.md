# The device: LG G Pad X 8.0 (T-Mobile), V521

The V521 is a 2016 arm64 tablet with 2 GB of RAM. LineageOS 14.1 (Android 7.1) is the newest
OS it has ever officially run, and official builds have since been discontinued.

## Hardware

| Item | Value |
|---|---|
| Model / codename | LG G Pad X 8.0 (T-Mobile), `v521` |
| Released | June 2016 |
| SoC | Qualcomm MSM8952 Snapdragon 617, arm64 |
| CPU / GPU | 8 × Cortex-A53 (4 × 1.5 GHz + 4 × 1.2 GHz) / Adreno 405 |
| RAM / storage | 2 GB / 16 GB, microSD up to 256 GB |
| Screen | 8" IPS LCD, 1200 × 1920 |
| Battery | 4650 mAh Li-Ion, not removable |
| Radios | LTE, 802.11 a/b/g/n Wi-Fi, Bluetooth 4.2 |
| Stock Android | 6.0.1 (an LG Android 7.0 update is reported; unverified) |
| Newest LineageOS | 14.1 (Android 7.1), branch `cm-14.1`, discontinued |
| Kernel | Linux 3.10, [`LineageOS/android_kernel_lge_msm8952`](https://github.com/LineageOS/android_kernel_lge_msm8952) |
| Existing NetHunter kernel | None ([NetHunter kernel list](https://stats.nethunter.com/kernels.html)) |

Source: [LineageOS wiki, v521](https://wiki.lineageos.org/devices/v521).

## Button combinations

| Mode | How to get there |
|---|---|
| Bootloader (fastboot) | Power off, then hold **Volume Up + Power**. Or `adb reboot bootloader`. |
| Recovery | Power off, hold **Volume Down + Power** until the LG logo appears, release **Power** for a second, then hold it again until recovery appears. |
| LG download mode (LGUP / KDZ) | Typically: power off, hold **Volume Up** and plug in USB. Unverified on the V521. |

## Build facts (device tree `cm-14.1`)

Taken from [`android_device_lge_v521`](https://github.com/LineageOS/android_device_lge_v521/tree/cm-14.1).
Phase 4 needs these values to repack a boot image.

| Setting | Value |
|---|---|
| Kernel source | `kernel/lge/msm8952` (branch `cm-14.1`) |
| Kernel defconfig | `lineageos_v521_defconfig` |
| Kernel arch | `arm64`, DTB appended (`Image.gz-dtb`) |
| Kernel base / page size / tags offset | `0x80000000` / `2048` / `0x00000100` |
| Kernel cmdline | `androidboot.hardware=qcom msm_rtb.filter=0x237 ehci-hcd.park=3 androidboot.bootdevice=7824900.sdhci lpm_levels.sleep_disabled=1` |
| Boot / recovery partition | 32 MiB each, measured on a V521 (the device tree says 64 MiB, which is wrong) |
| System partition | 3,095,707,648 bytes (about 2.9 GiB) |
| Userdata partition | 10,711,093,248 bytes (about 10 GiB) |
| Cache partition | 914,120,704 bytes (about 872 MiB) |
| Boot block device | `/dev/block/bootdevice/by-name/boot` |

## Checking a tablet's state

With USB debugging on and `adb` connected, these read-only commands show where a tablet stands:

| Command | What it tells you |
|---|---|
| `adb shell getprop ro.boot.flash.locked` | `0` = bootloader unlocked, `1` = locked |
| `adb shell getprop ro.boot.verifiedbootstate` | `orange` = unlocked, `green` = locked and verified |
| `adb shell getprop ro.crypto.state` | `encrypted` means TWRP (without crypto) needs Format Data |
| `adb shell getprop ro.build.version.release` | Android version (stock 7.0 is what LineageOS 14.1 expects) |

On an unlocked V521, Developer options shows **Enable OEM unlock** switched on and greyed out.

**Fastboot on firmware V52120n (Android 7.0):** the bootloader reports `unlocked: yes` and
`product: msm8952_b3_tmo_us`, but answers `unknown command` to both `fastboot boot` and
`fastboot flash`; only `fastboot reboot` works. On Windows it appears as
`USB\VID_18D1&PID_D00D`, which needs Google's USB driver installed by hand (Device Manager →
Have Disk → `android_winusb.inf` → *Android Bootloader Interface*).

**LG USB quirk:** with USB debugging on, the tablet may still offer only file transfer, so
`adb devices` lists nothing. Tap the USB notification and switch the mode (for example to
*Charging only*); the tablet then re-offers debugging and asks to trust the computer.

Do not paste `adb devices` output, `getprop` dumps or screenshots of *Hardware info* into
issues: they contain the serial number, MAC address and account names.

## Constraints that shape the plan

- **16 GB of storage.** Use NetHunter's minimal Kali filesystem, not the full one, and move
  captures off the tablet.
- **Android 7.1.** Current NetHunter app and installer releases may not support it. Keep an
  older release on hand.
- **Built-in Wi-Fi.** It probably lacks monitor mode and injection, so plan on a USB Wi-Fi
  adapter over OTG.
- **Battery age.** The battery is from about 2016. Check it for swelling before charging or
  flashing, and stop if the back cover bulges.
