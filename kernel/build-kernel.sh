#!/usr/bin/env bash
# Build LineageOS's cm-14.1 kernel for the LG G Pad X 8.0 (V521): 32-bit ARM, zImage-dtb.
#
# Run inside the build distro from Phase 0 (wsl -d lineage-build) after twrp/build-twrp.sh has
# synced ~/android/twrp: this script uses that tree's GCC 4.9 prebuilts.
#
#   bash kernel/build-kernel.sh              # LineageOS's kernel, unchanged
#   bash kernel/build-kernel.sh --nethunter  # plus USB Wi-Fi drivers, mac80211 and injection
#
# Unchanged: builds in $KERNEL_DIR (~/android/kernel-v521), output in its out/.
# --nethunter: builds in a git worktree beside it ($KERNEL_DIR-nethunter), which the script resets
# and patches on every run (only its out/ folder is kept). The patches are Kali's NetHunter kernel
# builder patches for 3.10, pinned by commit and SHA-256, plus this repository's
# patches/rtl88xxau-qcom-cfg80211-del-sta-v2.patch; the options are in kernel/nethunter.config.
# Modules end up stripped and signed in out/modules-staging/lib/modules/<release>/.
#
# LINKER: the AOSP toolchain's arm-linux-androideabi-ld is GNU gold, which cannot link this
# kernel: the image builds but hangs at the LG logo before any kernel log (tested 2026-12-20).
# The arm-linux-androidkernel-* names in the same folder use the same compiler and assembler
# with the GNU linker (ld.bfd), which is what LineageOS used. This script refuses gold.
set -euo pipefail

flavor=stock
case "${1:-}" in
  "") ;;
  --nethunter) flavor=nethunter ;;
  *) echo "usage: build-kernel.sh [--nethunter]" >&2; exit 2 ;;
esac

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
src="${KERNEL_DIR:-$HOME/android/kernel-v521}"
url=https://github.com/LineageOS/android_kernel_lge_msm8952
branch=cm-14.1
rev=180bd0fe2c182e957310be96d44478254e763d3f   # cm-14.1 tip; the official 20181124 build's kernel (3.10.84-g180bd0f)
tc="${TOOLCHAIN_DIR:-$HOME/android/twrp/prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.9/bin}"

# Kali NetHunter kernel builder, for its 3.10 patches.
nh_url=https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder
nh_dir="${NH_BUILDER_DIR:-$HOME/android/kali-nethunter-kernel-builder}"
nh_rev=e49544f3dea44724f354aa6fce76a59e781b18e7
# Applied in this order (the rtl8xxxu patch expects the rtl88xxau one already in place).
nh_patches=(
  "kali:add-rtl88xxau-5.6.4.2-drivers-3.10.patch 57a2c15fb255c6396b4b765fd5fe3dc16dea574184302471fbcdccb35a75accc"
  "repo:rtl88xxau-qcom-cfg80211-del-sta-v2.patch -"
  "kali:add-rtl8xxxu-with-rtl8188eus-drivers-3.10.patch fddc3e6956d72361b8d4d44d2aa4abe4cff5f1e3001ebd94e9dfd868dae9c0fa"
  "repo:rtl8xxxu-msm8952-3.10-fixes.patch -"
  "kali:add-mac80211-packet-injection-3.10.patch dbfd976917df8236c1fda6188d3e9eb61d03585b0de31932053c60db54872fce"
  "repo:msm8952-wireless-kconfig-source-ath.patch -"
  "repo:btusb-reset-param-bool.patch -"
  "repo:prima-netdev-notifier-own-wiphy-only.patch -"
)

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

build_dir="$src"
if [[ "$flavor" == nethunter ]]; then
  build_dir="$src-nethunter"
  export LOCALVERSION=-nethunter

  if [[ ! -d "$nh_dir/.git" ]]; then
    git clone -q --depth 1 "$nh_url" "$nh_dir"
  fi
  if [[ "$(git -C "$nh_dir" rev-parse HEAD)" != "$nh_rev" ]]; then
    git -C "$nh_dir" fetch -q --depth 1 origin "$nh_rev"
    git -C "$nh_dir" checkout -q --detach "$nh_rev"
  fi

  if [[ ! -e "$build_dir/.git" ]]; then
    git -C "$src" worktree add -q --detach "$build_dir" "$rev"
  fi
  [[ "$(git -C "$build_dir" rev-parse HEAD)" == "$rev" ]] || { echo "$build_dir is not at $rev" >&2; exit 1; }
  echo "== resetting $build_dir (out/ is kept) and applying the NetHunter patches"
  git -C "$build_dir" checkout -q -- .
  git -C "$build_dir" clean -q -fd -e out
  for entry in "${nh_patches[@]}"; do
    read -r name sum <<<"$entry"
    case "$name" in
      kali:*) p="$nh_dir/patches/3.10/${name#kali:}" ;;
      repo:*) p="$repo_dir/patches/${name#repo:}" ;;
    esac
    if [[ "$sum" != "-" ]]; then
      echo "$sum  $p" | sha256sum -c --quiet - || { echo "SHA-256 mismatch: $p" >&2; exit 1; }
    fi
    git -C "$build_dir" apply --whitespace=nowarn "$p"
    echo "   applied $(basename "$p")"
  done
fi

cd "$build_dir"
mkdir -p out
make O=out lineageos_v521_defconfig

if [[ "$flavor" == nethunter ]]; then
  cp out/.config out/.config.lineageos
  frag="$repo_dir/kernel/nethunter.config"
  while read -r sym val; do
    case "$val" in
      y) scripts/config --file out/.config --enable "$sym" ;;
      m) scripts/config --file out/.config --module "$sym" ;;
      n) scripts/config --file out/.config --disable "$sym" ;;
      *) echo "bad value '$val' for $sym in $frag" >&2; exit 1 ;;
    esac
  done < <(sed -e 's/#.*//' -e 's/=/ /' "$frag" | awk 'NF == 2')
  make O=out olddefconfig
  bad=0
  while read -r sym val; do
    if ! grep -q "^CONFIG_${sym}=${val}\$" out/.config; then
      echo "CONFIG_${sym} is not ${val} after olddefconfig: $(grep -E "^(# )?CONFIG_${sym}[ =]" out/.config || echo 'not offered')" >&2
      bad=1
    fi
  done < <(sed -e 's/#.*//' -e 's/=/ /' "$frag" | awk 'NF == 2 && $2 != "n"')
  (( bad == 0 )) || exit 1
  # Anything newly =y can change the kernel image itself, not just add modules: list it for review.
  echo "== options newly =y (built in, or settings of the new modules):"
  comm -13 <(grep '=y$' out/.config.lineageos | sort) <(grep '=y$' out/.config | sort) | sed 's/^/   /'
fi

# -fno-pic for modules, as LineageOS builds 32-bit kernels ("Unknown symbol _GLOBAL_OFFSET_TABLE_").
make O=out -j"$(nproc)" CFLAGS_MODULE=-fno-pic

img=out/arch/arm/boot/zImage-dtb
magic=$(od -A n -t x4 -j 36 -N 4 "$img" | tr -d ' ')
[[ "$magic" == "016f2818" ]] || { echo "$img is not an ARM zImage (magic $magic)" >&2; exit 1; }
# With a correct link, the first function in .text sits right at _stext. Gold put about 11.6 KB
# and a _GLOBAL_OFFSET_TABLE_ there instead.
awk '$3 == "_stext" { s = $1 } $3 == "asm_do_IRQ" { a = $1 } END { exit !(s != "" && s == a) }' out/System.map ||
  { echo "System.map: asm_do_IRQ is not at _stext; the kernel was not linked as LineageOS links it" >&2; exit 1; }

if [[ "$flavor" == nethunter ]]; then
  rm -rf out/modules-staging
  # Strips debug info, then signs with this build's key (CONFIG_MODULE_SIG_ALL); the kernel only
  # loads modules signed by the key built into it (CONFIG_MODULE_SIG_FORCE).
  make O=out INSTALL_MOD_PATH="$build_dir/out/modules-staging" INSTALL_MOD_STRIP=1 modules_install >/dev/null
  release=$(cat out/include/config/kernel.release)
  echo "== modules ($release):"
  find "out/modules-staging/lib/modules/$release" -name '*.ko' -printf '   %f\n' | sort
fi

echo "== banner: $(strings out/vmlinux | grep -m1 '^Linux version')"
echo "== done: $build_dir/$img ($(stat -c %s "$img") bytes, md5 $(md5sum "$img" | cut -d' ' -f1))"
