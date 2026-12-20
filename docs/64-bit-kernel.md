# Experiment: a 64-bit kernel under 32-bit Android

**Goal:** run an arm64 kernel on the V521 while LineageOS 14.1 stays 32-bit, so that an arm64
(`kali-arm64`) chroot can run next to it. Many newer agent runtimes and command-line tools (Bun,
Deno, several native AI agent CLIs) ship only for 64-bit ARM; Python and Node still have 32-bit ARM
builds. The tablet's Snapdragon 617 is a 64-bit chip; only its software is 32-bit.
**Status:** planned (2026-12-20), nothing built yet. Every step below is untested on a V521.

## What we know

- The kernel source has both configs: `arch/arm/configs/lineageos_v521_defconfig` (the one we
  build) and `arch/arm64/configs/lineageos_v521_defconfig`.
- LineageOS's `BoardConfig.mk` for the V521 has a 64-bit block behind `FORCE_64_BIT`; the published
  builds used the 32-bit one.
- LG's V52120f bootloader contains messages about decompressing a kernel image
  ("decompressing kernel image failed!!!", "decompress took more than 5sec"), the usual sign of
  Qualcomm's support for compressed arm64 kernels (`Image.gz-dtb`). Not yet confirmed by booting one.
- An arm64 kernel can run 32-bit Android through its 32-bit compatibility layer, but every
  Qualcomm driver the 32-bit vendor files talk to (graphics, camera, audio, Wi-Fi, ION) must
  handle 32-bit callers. That is the main risk.

## Plan

1. **Build** the unchanged arm64 kernel: `ARCH=arm64`, the AOSP `aarch64-linux-android-4.9`
   prebuilts through their `aarch64-linux-androidkernel-` names (GNU ld, not gold, the same lesson
   as [Phase 4](phase-4-nethunter-kernel.md#do-not-link-with-gold)), output `Image.gz-dtb`.
2. **Teach the installer arm64:** [`kernel/installer/update-binary`](../kernel/installer/update-binary)
   accepts only an ARM zImage today. The boot image header also needs checking for arm64 (kernel
   load address).
3. **Boot test** with the usual safety net: the saved boot image, and this project's TWRP through
   the key combo, which no longer wipes.
4. **Check the 32-bit userspace:** display, touch, Wi-Fi, audio, camera, sensors, battery.
5. **arm64 Kali chroot:** install NetHunter's arm64 rootfs next to the armhf one; run an agent
   runtime in it.
6. **NetHunter patches** on arm64: the same Kali patches and our fixes, modules built for arm64.

## Checkpoint

- [ ] arm64 kernel builds
- [ ] Tablet boots LineageOS 14.1 (32-bit) on it
- [ ] Hardware works: display, touch, Wi-Fi, audio, camera, sensors, charging
- [ ] arm64 Kali chroot runs
- [ ] An arm64-only agent runtime runs in it
- [ ] NetHunter features on arm64: HID, injection, USB Wi-Fi
