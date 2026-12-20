# The device: LG G Pad X 8.0 (T-Mobile), V521

The V521 is a 2016 tablet with a 64-bit Snapdragon 617 and 2 GB of RAM, but everything it runs is
**32-bit ARM**: the stock kernel and userspace, and the published LineageOS 14.1 builds (checked
2026-12-19). LineageOS 14.1 (Android 7.1) is the newest OS it has ever officially run, and official
builds have since been discontinued.

## Hardware

| Item | Value |
|---|---|
| Model / codename | LG G Pad X 8.0 (T-Mobile), `v521` |
| Released | June 2016 |
| SoC | Qualcomm MSM8952 Snapdragon 617 (64-bit CPU; kernel and userspace are 32-bit ARM) |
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
| Bootloader (fastboot) | Power off, then hold **Volume Up + Power**. Or `adb reboot bootloader`. Holding **Volume Down + Power** straight through the LG logo also lands here (seen on a V521, 2026-12-20). |
| Recovery | Power off, hold **Volume Down + Power** until the LG logo appears, release **Power** for a second, then hold it again. A white **Factory data reset** screen appears; **Yes, Yes** starts recovery **and asks it to wipe `/data`**: stock recovery and most TWRP builds do wipe. This project's TWRP ignores the request ([details](../twrp/README.md#getting-into-twrp-with-the-keys)). With Android running, use `adb reboot recovery` instead. |
| LG download mode (LGUP / KDZ) | Power off, hold **Volume Up** and plug in USB: a **Firmware Update** screen (verified on a V521, 2026-12-19). |

### USB IDs

Seen on a V521 (2026-12-19). Useful for usbipd and for telling the modes apart in Windows:

| Mode | VID:PID | Shows in Windows as |
|---|---|---|
| Android, charging with USB debugging | `1004:61f9` | ADB interface |
| Android, File transfer | `1004:633e` | LGE Mobile USB Composite Device (MTP + ADB) |
| Download mode, and LG kernels early in boot | `1004:633a` | LGE AndroidNet USB Modem + Serial Port (COMx) |
| LineageOS kernel with no user-space running | `1004:6340` | LGE AndroidNet USB Serial Port |
| TWRP | `18d1:4ee2` | Android Composite ADB Interface + MTP "LG-V521" |
| Fastboot | `18d1:d00d` | Android device without a driver (see below) |
| LineageOS with `hid` added to the USB functions (Phase 4) | `1004:633a` | adds *HID Keyboard Device* and *HID-compliant mouse* |

### The two USB ports

Besides micro-USB, the V521 has a **full-size USB-A host port** under a flap on the top edge (for
flash drives, keyboards, Wi-Fi adapters). Both ports share one USB controller (`msm_otg`), so
only one works at a time (seen on a V521, 2026-12-20):

- PC cable in micro-USB at boot or with nothing in the top port: USB device mode (adb, MTP, HID);
  the top port is off.
- Something in the top port and no PC cable: USB host mode (USB 2.0 high speed, 500 mA). Plugging
  a PC cable in afterwards only charges; adb then has to run over Wi-Fi.

## Build facts (device tree `cm-14.1`)

Taken from [`android_device_lge_v521`](https://github.com/LineageOS/android_device_lge_v521/tree/cm-14.1).
Phase 4 needs these values to repack a boot image.

| Setting | Value |
|---|---|
| Kernel source | `kernel/lge/msm8952` (branch `cm-14.1`) |
| Kernel defconfig | `lineageos_v521_defconfig` |
| Kernel arch | The tree's `BoardConfig.mk` has a 64-bit and a 32-bit configuration. The published LineageOS 14.1 builds use the **32-bit** one: a 32-bit ARM zImage with appended DTBs, and a 32-bit installer (checked on the 20181124 build) |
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

**Fastboot on V52120f:** the bootloader (`aboot` in the KDZ) contains only these fastboot commands:
`getvar`, `download`, `reboot`, `reboot-bootloader`, `oem lock`/`unlock`, `flashing lock`/`unlock`
and `*get_unlock_ability`. There is no `reboot-recovery`, `flash`, `erase` or working `boot`, so
fastboot cannot start or write recovery (in Qualcomm's bootloader code the lock and unlock commands
also wipe `/data`). Read from the binary's strings, 2026-12-20.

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
