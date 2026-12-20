#!/usr/bin/env bash
# Build LineageOS's cm-14.1 kernel for the LG G Pad X 8.0 (V521): 32-bit ARM, zImage-dtb.
#
# Run inside the build distro from Phase 0 (wsl -d lineage-build) after twrp/build-twrp.sh has
# synced ~/android/twrp: this script uses that tree's GCC 4.9 prebuilts.
#
#   bash kernel/build-kernel.sh
#
# Output: $KERNEL_DIR/out/arch/arm/boot/zImage-dtb, plus 16 modules under $KERNEL_DIR/out.
#
# LINKER: the AOSP toolchain's arm-linux-androideabi-ld is GNU gold, which cannot link this
# kernel: the image builds but hangs at the LG logo before any kernel log (tested 2026-12-20).
# The arm-linux-androidkernel-* names in the same folder use the same compiler and assembler
# with the GNU linker (ld.bfd), which is what LineageOS used. This script refuses gold.
set -euo pipefail

src="${KERNEL_DIR:-$HOME/android/kernel-v521}"
url=https://github.com/LineageOS/android_kernel_lge_msm8952
branch=cm-14.1
rev=180bd0fe2c182e957310be96d44478254e763d3f   # cm-14.1 tip; the official 20181124 build's kernel (3.10.84-g180bd0f)
tc="${TOOLCHAIN_DIR:-$HOME/android/twrp/prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.9/bin}"

if [[ ! -d "$src/.git" ]]; then
  git clone -q --depth 1 -b "$branch" "$url" "$src"
fi
have=$(git -C "$src" rev-parse HEAD)
[[ "$have" == "$rev" ]] || { echo "$src is at $have, expected $rev" >&2; exit 1; }

export ARCH=arm
export CROSS_COMPILE="$tc/arm-linux-androidkernel-"
# A neutral, reproducible identity in the kernel banner (otherwise it records the build PC's
# user name, host name and local time zone).
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=lineage-build TZ=UTC LC_ALL=C

ld_version=$("${CROSS_COMPILE}ld" --version | head -n 1)
case "$ld_version" in
  "GNU ld "*) ;;
  *) echo "Refusing to build: ${CROSS_COMPILE}ld is '$ld_version', not GNU ld (bfd)." >&2; exit 1 ;;
esac
echo "== compiler: $("${CROSS_COMPILE}gcc" --version | head -n 1)"
echo "== linker:   $ld_version"

cd "$src"
mkdir -p out
make O=out lineageos_v521_defconfig
# -fno-pic for modules, as LineageOS builds 32-bit kernels ("Unknown symbol _GLOBAL_OFFSET_TABLE_").
make O=out -j"$(nproc)" CFLAGS_MODULE=-fno-pic

img=out/arch/arm/boot/zImage-dtb
magic=$(od -A n -t x4 -j 36 -N 4 "$img" | tr -d ' ')
[[ "$magic" == "016f2818" ]] || { echo "$img is not an ARM zImage (magic $magic)" >&2; exit 1; }
# With a correct link, the first function in .text sits right at _stext. Gold put about 11.6 KB
# and a _GLOBAL_OFFSET_TABLE_ there instead.
awk '$3 == "_stext" { s = $1 } $3 == "asm_do_IRQ" { a = $1 } END { exit !(s != "" && s == a) }' out/System.map ||
  { echo "System.map: asm_do_IRQ is not at _stext; the kernel was not linked as LineageOS links it" >&2; exit 1; }

echo "== banner: $(strings out/vmlinux | grep -m1 '^Linux version')"
echo "== done: $src/$img ($(stat -c %s "$img") bytes, md5 $(md5sum "$img" | cut -d' ' -f1))"
