#!/usr/bin/env bash
# Build TWRP for the LG G Pad X 8.0 (V521). Run inside the lineage-build WSL distro
# (or any Ubuntu 18.04 x86-64 host with the LineageOS 14.1 build tools).
#
#   bash twrp/build-twrp.sh             # sync sources (first run), build, copy the image out
#   bash twrp/build-twrp.sh --no-sync   # rebuild without touching the sources
#
# Sources go to ~/android/twrp on the Linux filesystem (override with TWRP_TREE).
# The image lands in downloads/ as twrp-<version>-v521-<date>.img with a .sha256 beside it.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tree="${TWRP_TREE:-$HOME/android/twrp}"
rom="$repo_dir/downloads/lineage-14.1-20181124-nightly-v521-signed.zip"
recovery_limit=33554432   # BOARD_RECOVERYIMAGE_PARTITION_SIZE

sync=1
[[ "${1:-}" == "--no-sync" ]] && sync=0
[[ -f "$rom" ]] || { echo "Missing $rom. Run scripts/fetch.sh lineage first." >&2; exit 1; }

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
python3 "$repo_dir/twrp/extract_kernel.py" "$rom" device/lge/v521/prebuilt/kernel

echo "== build"
export ALLOW_MISSING_DEPENDENCIES=true LC_ALL=C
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

# The image must not carry the build machine's identity (see docs/build-host.md).
props=out/target/product/v521/recovery/root/default.prop
grep -E '^ro\.build\.(host|user)=' "$props" || true

version=$(grep -m1 'define TW_MAIN_VERSION_STR' bootable/recovery/variables.h | cut -d'"' -f2)
name="twrp-${version}-v521-$(date -u +%Y%m%d).img"
mkdir -p "$repo_dir/downloads"
cp "$img" "$repo_dir/downloads/$name"
( cd "$repo_dir/downloads" && sha256sum "$name" | tee "$name.sha256" )
echo "== done: downloads/$name ($size bytes, limit $recovery_limit)"
