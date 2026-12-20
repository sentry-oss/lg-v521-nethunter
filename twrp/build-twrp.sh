#!/usr/bin/env bash
# Build TWRP for the LG G Pad X 8.0 (V521). Run inside the lineage-build WSL distro
# (or any Ubuntu 18.04 x86-64 host with the LineageOS 14.1 build tools and python2).
#
#   bash twrp/build-twrp.sh             # sync sources (first run), build, copy the image out
#   bash twrp/build-twrp.sh --no-sync   # rebuild without touching the sources
#
# The V521 is 32-bit end to end, so TWRP is built for 32-bit ARM. Its kernel is LG's own
# V52120f kernel, taken from the stock recovery image inside the pinned V52120f KDZ
# (scripts/fetch.sh firmware-stock) with kdztools; LG's recovery drives this tablet's display
# with exactly that kernel, command line and memory layout.
#
# Sources go to ~/android/twrp on the Linux filesystem (override with TWRP_TREE).
# The image lands in downloads/ as twrp-<version>-v521-<date>.img with a .sha256 beside it.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tree="${TWRP_TREE:-$HOME/android/twrp}"
kdztools="${KDZTOOLS_DIR:-$HOME/android/kdztools}"
kdztools_rev=4eaa7f711512ec2887a81e220155c0915205d980
recovery_limit=33554432   # BOARD_RECOVERYIMAGE_PARTITION_SIZE

sync=1
[[ "${1:-}" == "--no-sync" ]] && sync=0

kdz=""
for k in "$repo_dir/downloads/V52120f_00_1209.kdz" "$repo_dir/downloads/firmware/V52120f_00_1209.kdz"; do
  [[ -f "$k" ]] && { kdz="$k"; break; }
done
[[ -n "$kdz" ]] || { echo "Missing the V52120f KDZ. Run scripts/fetch.sh firmware-stock first." >&2; exit 1; }
command -v python2 >/dev/null || { echo "python2 is needed for kdztools' undz.py (sudo apt install python)." >&2; exit 1; }

mkdir -p "$tree"
cd "$tree"
if (( sync )); then
  echo "== sync sources into $tree"
  [[ -d .repo ]] || repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_omni.git -b twrp-7.1
  repo sync -c -j"$(nproc)" --no-clone-bundle --no-tags --optimized-fetch --force-sync -q
fi

echo "== device tree"
mkdir -p device/lge/v521/prebuilt
rsync -a --delete --exclude prebuilt "$repo_dir/twrp/device/lge/v521/" device/lge/v521/

echo "== LG V52120f kernel, from the stock recovery image in $(basename "$kdz")"
work="$tree/out/stock-v52120f"
rec="$work/rec/recovery.image"
if [[ ! -f "$rec" ]]; then
  [[ -d "$kdztools/.git" ]] || git clone -q https://github.com/ehem/kdztools "$kdztools"
  git -C "$kdztools" checkout -q --force "$kdztools_rev"   # also drops an earlier copy of the patch
  git -C "$kdztools" apply "$repo_dir/patches/kdztools-undz-pad-warning.patch"
  rm -rf "$work" && mkdir -p "$work"
  python3 "$kdztools/unkdz.py" -f "$kdz" -x -d "$work/kdz" >/dev/null
  dz=$(ls "$work"/kdz/*.dz)
  # undz -l prints lines like " 18/13 : recovery_229376.bin (15996326 bytes)"
  id=$(python2 "$kdztools/undz.py" -f "$dz" -l 2>/dev/null |
       awk -F' : ' '$2 ~ /^recovery_[0-9]+\.bin/ { split($1, a, "/"); gsub(/ /, "", a[1]); print a[1]; exit }')
  [[ -n "$id" ]] || { echo "No recovery slice found in $dz" >&2; exit 1; }
  python2 "$kdztools/undz.py" -f "$dz" -s "$id" -d "$work/rec" >/dev/null
  rm -rf "$work/kdz"   # 1.7 GB; only the recovery image is kept
fi
python3 "$repo_dir/twrp/extract_kernel.py" "$rec" device/lge/v521/prebuilt/kernel

echo "== build"
export ALLOW_MISSING_DEPENDENCIES=true LC_ALL=C
# Build properties in UTC (ro.build.date would otherwise record the build machine's time zone), and
# regenerated on every build: an incremental build otherwise keeps an older build's date.
export TZ=UTC
rm -f out/target/product/v521/obj/ETC/system_build_prop_intermediates/build.prop \
      out/target/product/v521/root/default.prop out/target/product/v521/recovery/root/default.prop
set +u   # envsetup.sh and lunch read unset variables
source build/envsetup.sh
lunch omni_v521-eng
make -j"$(nproc)" recoveryimage
set -u

img=out/target/product/v521/recovery.img
size=$(stat -c %s "$img")
if (( size > recovery_limit )); then
  echo "recovery.img is $size bytes, over the $recovery_limit-byte partition limit" >&2; exit 1
fi
init_arch=$(file -b out/target/product/v521/recovery/root/init)
[[ "$init_arch" == *"ELF 32-bit"*"ARM"* ]] || { echo "TWRP's /init is not 32-bit ARM: $init_arch" >&2; exit 1; }

# The image must not carry the build machine's identity (see docs/build-host.md).
props=out/target/product/v521/recovery/root/default.prop
grep -E '^ro\.build\.(host|user)=' "$props" || true

version=$(grep -m1 'define TW_MAIN_VERSION_STR' bootable/recovery/variables.h | cut -d'"' -f2)
name="twrp-${version}-v521-$(date -u +%Y%m%d).img"
mkdir -p "$repo_dir/downloads"
cp "$img" "$repo_dir/downloads/$name"
( cd "$repo_dir/downloads" && sha256sum "$name" | tee "$name.sha256" )
echo "== done: downloads/$name ($size bytes, limit $recovery_limit)"
