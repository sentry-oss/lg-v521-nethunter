# Phase 4: build a NetHunter kernel for the V521

**Result:** a kernel with USB HID gadget support, Wi-Fi injection and drivers for common USB Wi-Fi
adapters.
**Needs:** the build distro from [Phase 0](build-host.md) with the TWRP tree synced
([`twrp/build-twrp.sh`](../twrp/README.md#build)), this project's TWRP on the recovery partition, and
a copy of the current boot image off the tablet.
**Status:** step 1 works on a real V521 (2026-12-20): LineageOS's kernel, built from source
unchanged, boots the tablet with Wi-Fi and Magisk root. The NetHunter changes are not started yet.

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

## Add the NetHunter features (next)

Not started. The plan, using Kali's
[kernel builder](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder)
or the same changes made by hand:

1. Patches: the HID keyboard and mouse patch for 3.10 (kernels older than 4.x need it) and the
   mac80211 injection patch. Save any build fixes the old tree needs under `patches/`.
2. Configuration, following Kali's kernel configuration pages:
   - USB gadget: HID function, configfs
   - Wireless: mac80211 and cfg80211, plus Realtek RTL8188EUS / RTL88XXAU, Atheros `ath9k_htc`
     and Ralink `rt2800usb` drivers (built in or as modules)
   - Bluetooth USB, SDR (`rtl-sdr`), CAN and NFS only if you want them
3. Build, test and recover exactly as above. If you use Kali's builder, point it at the
   `arm-linux-androidkernel-` prefix, not `arm-linux-androideabi-`.

## Checkpoint

- [x] LineageOS's kernel compiles from source (2026-12-20)
- [x] The tablet boots with it: `/proc/version` shows `3.10.84-g180bd0fe (builder@lineage-build)`,
      SELinux enforcing, `wlan0` present, all 8 CPUs online, Magisk 25.2 root works
- [ ] NetHunter patches and configuration
- [ ] The tablet boots with the NetHunter kernel

Next: [Phase 5: package, flash and test](phase-5-package-and-test.md).
