# Phase 4: build a NetHunter kernel for the V521

**Result:** a kernel with USB HID gadget support, Wi-Fi injection and drivers for common USB Wi-Fi
adapters.
**Needs:** the x86-64 build host from [Phase 0](build-host.md), and a TWRP backup of the current
boot partition.
**Status:** draft, not yet tested.

No NetHunter kernel exists for the V521, so this phase patches LineageOS's own `cm-14.1`
kernel with Kali's
[kernel builder](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder).

## Kernel facts

| Item | Value |
|---|---|
| Source | [`LineageOS/android_kernel_lge_msm8952`](https://github.com/LineageOS/android_kernel_lge_msm8952), branch `cm-14.1` |
| Version | Linux 3.10 |
| Defconfig | `lineageos_v521_defconfig` |
| Arch / image | `arm` (32-bit) / `zImage-dtb` (DTB appended): the published LineageOS 14.1 kernel is a 32-bit ARM zImage (checked 2026-12-19). To confirm against the defconfig before building |

The boot image header values (base, page size, cmdline) are in [device.md](device.md#build-facts-device-tree-cm-141).

## Steps

1. **Get the builder and the kernel:**

   ```bash
   git clone https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder
   cd kali-nethunter-kernel-builder
   git clone -b cm-14.1 https://github.com/LineageOS/android_kernel_lge_msm8952 kernel
   ```

2. **Configure the builder.** Create `local.config` from the builder's examples and set: arch
   `arm` (32-bit, like the published LineageOS kernel), a 32-bit ARM GCC 4.9 (or matching Clang)
   toolchain, defconfig `lineageos_v521_defconfig`, and the kernel path.
3. **Apply patches** from the builder's patch menu:
   - the HID keyboard and mouse patch for 3.10 (needed on kernels older than 4.x)
   - the mac80211 injection patch
   - any build fixes the old tree needs (save them under `patches/`)
4. **Configure** (`make menuconfig` through the builder), following Kali's kernel
   configuration pages:
   - USB gadget: HID function, configfs
   - Wireless: mac80211 and cfg80211, plus Realtek RTL8188EUS / RTL88XXAU, Atheros
     `ath9k_htc` and Ralink `rt2800usb` drivers (built in or as modules)
   - Bluetooth USB, SDR (`rtl-sdr`), CAN and NFS only if you want them
5. **Build** and collect `Image.gz-dtb` plus any modules.
6. **Test without installing.** Unpack the current boot image (from the TWRP backup), swap in
   the new kernel and repack it with the same header values. `magiskboot unpack` and
   `magiskboot repack` preserve them. Then:

   ```sh
   fastboot boot boot-nethunter.img
   ```

   If it bootloops, power off. The installed boot partition is untouched. If the bootloader
   rejects `fastboot boot`, flash to `boot` instead, with the TWRP backup ready to restore.

## Checkpoint

- [ ] Kernel compiles
- [ ] Tablet boots with the test kernel
- [ ] `cat /proc/version` shows the new build

Next: [Phase 5: package, flash and test](phase-5-package-and-test.md).
