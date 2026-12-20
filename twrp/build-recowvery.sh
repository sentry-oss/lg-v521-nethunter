#!/usr/bin/env bash
# Build recowvery as 32-bit ARM binaries for installing TWRP on the LG G Pad X 8.0 (V521).
#
# recowvery (github.com/jcadduono/android_external_dirtycow) writes a custom recovery from inside
# Android on firmware that still has the Dirty COW kernel bug (CVE-2016-5195). On the V521 that
# means V52120f; see docs/install-twrp-recowvery.md. Stock V521 firmware is 32-bit only
# (armeabi-v7a), so the 64-bit binaries other guides ship do not run on it. This script builds
# them for the 32-bit side of the TWRP tree instead, then trims build metadata the loader never
# reads so each replacement fits in the stock file it overwrites (twrp/sstrip_elf.py).
#
# Run inside the lineage-build WSL distro, after twrp/build-twrp.sh has synced the tree:
#
#   bash twrp/build-recowvery.sh
#
# Output goes to ~/recowvery-v521 on the Linux filesystem (override with RECOWVERY_OUT). Keep it
# there: Windows Defender quarantines the dirtycow binary as soon as it is written to a Windows
# drive (detection Exploit:Linux/CVE-2016-5195), which is expected for this tool.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tree="${TWRP_TREE:-$HOME/android/twrp}"
out="${RECOWVERY_OUT:-$HOME/recowvery-v521}"

# The exact sources this project built and checked.
dirtycow_url=https://github.com/jcadduono/android_external_dirtycow
dirtycow_rev=8a4563bf569ac8973748803cba35ffda40f5e608
libbootimg_url=https://github.com/jcadduono/android_external_libbootimg
libbootimg_branch=android-6.0
libbootimg_rev=a169df84c91ec672ac80db847aab0c0d4f42032d

modules=(dirtycow recowvery-applypatch recowvery-app_process recowvery-run-as)
binaries=(dirtycow recowvery-applypatch recowvery-app_process32 recowvery-run-as)

[[ -f "$tree/build/envsetup.sh" ]] || {
  echo "No TWRP tree at $tree. Run twrp/build-twrp.sh first." >&2; exit 1; }

# fetch <dir> <url> <branch or ""> <commit>: clone if needed and check out the pinned commit.
fetch() {
  local dir=$1 url=$2 branch=$3 rev=$4
  [[ -d "$dir/.git" ]] || git clone -q ${branch:+-b "$branch"} "$url" "$dir"
  if ! git -C "$dir" cat-file -e "$rev^{commit}" 2>/dev/null; then
    git -C "$dir" fetch -q origin "$rev" || git -C "$dir" fetch -q --unshallow origin
  fi
  git -C "$dir" checkout -q --force "$rev"   # also undoes the Android.mk edit of an earlier run
}

echo "== sources"
fetch "$tree/external/dirtycow" "$dirtycow_url" "" "$dirtycow_rev"
fetch "$tree/external/libbootimg" "$libbootimg_url" "$libbootimg_branch" "$libbootimg_rev"

# recowvery runs on stock V52120f, which is 32-bit. Pin every module to 32-bit ARM, which also
# keeps this right on a tree whose primary arch is arm64 (as this one was at first).
sed -i '/include \$(CLEAR_VARS)/a LOCAL_MULTILIB := 32' "$tree/external/dirtycow/Android.mk"

echo "== build"
cd "$tree"
export ALLOW_MISSING_DEPENDENCIES=true LC_ALL=C
set +u   # envsetup.sh and lunch read unset variables
source build/envsetup.sh
lunch omni_v521-eng
make -j"$(nproc)" "${modules[@]}"
set -u

echo "== collect"
bin="$tree/out/target/product/v521/system/bin"
mkdir -p "$out"
for b in "${binaries[@]}"; do
  if ! file -b "$bin/$b" | grep -q 'ELF 32-bit LSB.*ARM'; then
    echo "$b is not a 32-bit ARM binary: $(file -b "$bin/$b")" >&2; exit 1
  fi
  cp "$bin/$b" "$out/"
done

# recowvery cannot make the files it replaces any larger, and stock run-as (17,944 bytes on
# V52120n) is smaller than the build's output. Drop the build metadata past the loaded
# segments; code and data are untouched (see sstrip_elf.py).
echo "== trim"
( cd "$out" && python3 -I "$repo_dir/twrp/sstrip_elf.py" "${binaries[@]}" )
for b in "${binaries[@]}"; do
  file -b "$out/$b" | grep -q 'ELF 32-bit LSB.*ARM' || {
    echo "$b is no longer a valid 32-bit ARM ELF after trimming" >&2; exit 1; }
done
( cd "$out" && sha256sum "${binaries[@]}" | tee SHA256SUMS )
echo "== done: ${#binaries[@]} binaries in $out"
