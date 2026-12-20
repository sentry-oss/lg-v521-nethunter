# Phase 4: build a NetHunter kernel for the V521

**Result:** a kernel with USB HID gadget support, Wi-Fi injection and drivers for common USB Wi-Fi
adapters.
**Needs:** the build distro from [Phase 0](build-host.md) with the TWRP tree synced
([`twrp/build-twrp.sh`](../twrp/README.md#build)), this project's TWRP on the recovery partition, and
a copy of the current boot image off the tablet.
**Status:** works on a real V521 (2026-12-20). LineageOS's kernel, built from source unchanged,
boots the tablet; so does the NetHunter build (`3.10.84-nethunter`), whose USB Wi-Fi, mac80211 and
Bluetooth modules load at boot from a Magisk module. Tested: HID keyboard and mouse, and a Netgear
A6100 (RTL8811AU) in monitor mode with packet injection. Other adapters: built, not yet tried.

No NetHunter kernel exists for the V521, so this phase builds LineageOS's own `cm-14.1` kernel
first, then adds the NetHunter features to it.

## Kernel facts

| Item | Value |
|---|---|
| Source | [`LineageOS/android_kernel_lge_msm8952`](https://github.com/LineageOS/android_kernel_lge_msm8952), branch `cm-14.1`, commit `180bd0fe` (the branch tip, and the kernel in the official 20181124 build: `3.10.84-g180bd0f`) |
| Version | Linux 3.10.84 |
| Defconfig | `lineageos_v521_defconfig` (its config matches the official kernel's embedded config line for line) |
| Arch / image | `arm` (32-bit) / `zImage-dtb`: zImage with the four `msm8952-b3_tmo_us` device trees appended; the bootloader picks one |
| Compiler | AOSP `arm-linux-androideabi-4.9` (GCC 4.9 20150123), the same as the official build |
| Linker | **GNU ld (bfd)**, through the `arm-linux-androidkernel-` tool names. Not gold, see below |
| Boot image | The current boot image with only the kernel replaced (header, ramdisk and command line kept) |

The boot image header values are in [device.md](device.md#build-facts-device-tree-cm-141).

## Do not link with gold

The AOSP toolchain's `arm-linux-androideabi-ld` is GNU **gold**. A kernel linked with it builds
without errors but does not boot: the tablet stays on the LG logo, USB never appears, and the
kernel leaves no log in `/sys/fs/pstore`, because it stops before its pstore driver starts.

Comparing its `System.map` with the official kernel's symbols (recovered with
[vmlinux-to-elf](https://github.com/marin-m/vmlinux-to-elf)) showed why. Gold put about 11.6 KB and
a `_GLOBAL_OFFSET_TABLE_` at the very start of `.text`, between `_stext` and the first function, and
left out linker-script symbols such as `__start___bug_table`. Linked with `ld.bfd`, the same
objects give the official kernel's layout: every code address from `_text` to the start of
read-only data is the same as in the official kernel.

The same folder has `arm-linux-androidkernel-gcc`, `-as` and `-ld`. The compiler and assembler are
the same files; `-ld` is `ld.bfd`. [`build-kernel.sh`](../kernel/build-kernel.sh) uses them, refuses
to build if `ld` turns out to be gold, and checks `System.map` afterwards.

## Build and test a kernel

1. **Build** inside `wsl -d lineage-build`:

   ```bash
   cd /mnt/d/LGXPAD                   # wherever you cloned this repository
   bash kernel/build-kernel.sh        # clones the kernel into ~/android/kernel-v521 on the first run
   ```

   The banner reads `builder@lineage-build` and UTC time, not your PC's user, host name or
   time zone.

2. **Copy the current boot image off the tablet.** As root in Android:

   ```sh
   su -c 'dd if=/dev/block/bootdevice/by-name/boot of=/data/local/tmp/boot-current.img && chmod 644 /data/local/tmp/boot-current.img'
   ```

   then `adb pull /data/local/tmp/boot-current.img` and keep it on the PC. Do not stream it with
   `adb exec-out su -c dd …`: that path corrupts binary data.

3. **Make the test image**, the current boot image with only the kernel swapped:

   ```bash
   bash kernel/swap_kernel.sh boot-current.img ~/android/kernel-v521/out/arch/arm/boot/zImage-dtb boot-test.img
   ```

4. **Flash it from TWRP.** There is no `fastboot boot` on this bootloader, so a kernel can only be
   tested by writing it to `boot`. [`flash_boot.sh`](../kernel/flash_boot.sh) refuses to write unless
   your TWRP is on the recovery partition (pass its md5 and size), then reads the result back:

   ```sh
   adb reboot recovery
   adb push boot-test.img /tmp/
   adb push kernel/flash_boot.sh /tmp/
   adb shell sh /tmp/flash_boot.sh /tmp/boot-test.img <boot-test md5> <TWRP image md5> <TWRP image size>
   adb reboot
   ```

5. **Check** with `adb shell cat /proc/version`: it shows your build.

## If the new kernel does not boot

The tablet stays on the LG logo. To get back:

1. Hold **Power** about 10 seconds until it restarts, then hold **Volume Down + Power**. When the
   LG logo appears, let go of Power for about a second and press it again. Keep Volume Down held.
2. The white **Factory data reset** screen appears. Choose **Yes**, then **Yes**.
   **This is safe only with this project's TWRP.** The bootloader then asks recovery to wipe
   `/data`. TWRP built with `TW_IGNORE_MISC_WIPE_DATA` ignores that and just opens; other builds
   wipe. See [the TWRP notes](../twrp/README.md#getting-into-twrp-with-the-keys).
3. In TWRP, write the copy of the old boot image back with `flash_boot.sh`, then `adb reboot`.

## The NetHunter kernel

```bash
bash kernel/build-kernel.sh --nethunter   # kernel + signed modules, in ~/android/kernel-v521-nethunter
bash kernel/make-modules-zip.sh           # downloads/v521-nethunter-modules-3.10.84-nethunter.zip
bash kernel/swap_kernel.sh boot-current.img ~/android/kernel-v521-nethunter/out/arch/arm/boot/zImage-dtb boot-nethunter.img
```

The simplest way to install both is the TWRP installer from
[Phase 5](phase-5-package-and-test.md) (`make-installer-zip.sh`). By hand: flash
`boot-nethunter.img` as in step 4 above, install the zip with
`adb shell su -c "magisk --install-module /data/local/tmp/<zip>"`, and reboot. Install the zip and
the kernel from the same build: the kernel only loads modules signed by its own build key
(`CONFIG_MODULE_SIG_FORCE`), and the zip's `service.sh` loads nothing if `uname -r` differs.

What `--nethunter` adds, on top of the same commit:

| Feature | How |
|---|---|
| **HID keyboard and mouse** | Already in LineageOS's kernel: the android gadget has a `hid` function with NetHunter's keyboard and mouse descriptors, so Kali's 3.10 HID patch is not needed |
| **mac80211 with packet injection** | `MAC80211=m` plus Kali's `add-mac80211-packet-injection-3.10.patch` (cfg80211 was already built in for the tablet's own Wi-Fi) |
| **Realtek RTL8812AU / 8821AU / 8811AU / 8814AU** | Kali's `rtl88xxau` 5.6.4.2 driver (`88XXau.ko`), which does monitor mode and injection without mac80211 |
| **Realtek RTL8188EUS and other RTL8xxxU** | Kali's `rtl8xxxu` backport |
| **Atheros AR9271 / AR7010** | In-tree `ath9k_htc`, after restoring the Atheros Kconfig menu |
| **Ralink RT2800 family, Realtek RTL8187** | In-tree `rt2800usb`, `rtl8187` |
| **USB Bluetooth** | In-tree `btusb` and `ath3k` (Qualcomm's `btusb` needs functions from `ath3k`) |

Kali's patches come from the
[kernel builder](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder)
at a pinned commit, each checked by SHA-256. Four small fixes of ours make them build on this
Qualcomm tree, whose build treats some warnings as errors, and a fifth stops Qualcomm's own Wi-Fi
driver (prima) from crashing the kernel when a USB adapter is removed: see
[patches/](../patches/README.md).
All drivers are modules (options in [`nethunter.config`](../kernel/nethunter.config)), so the
kernel image is about 100 bytes larger than the unchanged build. The modules zip also carries the
firmware they ask for, from `linux-firmware` at a pinned tag and checked against
[`firmware.sha256`](../kernel/firmware.sha256); the firmware is downloaded at build time, never
stored here.

### Using a USB adapter on the tablet

The V521 has a **full-size USB port** under a flap on the top edge, but it shares one USB
controller with the micro-USB port:

- With a PC cable in the micro-USB port, the controller is a USB device (adb, file transfer, HID)
  and the top port is off.
- With an adapter in the top port and no PC cable, the controller is a USB host and the adapter
  works. A PC cable plugged in afterwards only charges.

So while an adapter is in, use adb over Wi-Fi: `adb tcpip 5555` while the cable is still in, then
`adb connect <tablet IP>:5555`. `setprop persist.adb.tcp.port 5555` (as root) keeps it across
reboots; set it back to an empty value when you are done. Connections still need the PC's adb key
to be authorized on the tablet.

### Tested on a V521

Netgear A6100 (RTL8811AU, USB ID `0846:9052`) in the top port, from the Kali chroot (`apt install
iw aircrack-ng tcpdump wireless-tools`), aimed only at our own access point:

- `iw dev wlan1 set type monitor`: about 950 frames received in 5 seconds on channel 11
- `aireplay-ng -9 -e <own SSID> -a <own BSSID> wlan1`: `Injection is working!`, 30/30 (100 %)

HID: with `hid` added to `/sys/class/android_usb/android0/functions`, the tablet creates
`/dev/hidg0` and `/dev/hidg1`, and Windows lists a *HID Keyboard Device* and a *HID-compliant
mouse* next to adb. (Nothing was sent to them in this test.)

## Checkpoint

- [x] LineageOS's kernel compiles from source (2026-12-20)
- [x] The tablet boots with it: `/proc/version` shows `3.10.84-g180bd0fe (builder@lineage-build)`,
      SELinux enforcing, `wlan0` present, all 8 CPUs online, Magisk 25.2 root works
- [x] NetHunter patches and configuration build (`3.10.84-nethunter`, 14 modules)
- [x] The tablet boots with the NetHunter kernel, and all 14 modules load at boot
- [x] HID keyboard and mouse gadget (enumerates on a Windows PC)
- [x] USB Wi-Fi: Netgear A6100 (RTL8811AU) monitor mode and injection
- [ ] Other adapters (AR9271, RTL8188EUS, RT2800, RTL8187) and USB Bluetooth: built, not yet tried

Next: [Phase 5: package, flash and test](phase-5-package-and-test.md).
