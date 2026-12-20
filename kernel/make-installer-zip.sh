#!/usr/bin/env bash
# Build the TWRP installer: the NetHunter kernel plus the Magisk module with its kernel modules.
#
#   bash kernel/build-kernel.sh --nethunter
#   bash kernel/make-modules-zip.sh
#   bash kernel/make-installer-zip.sh
#
# Output: downloads/v521-nethunter-installer-<kernel release>.zip and a .sha256 beside it.
# Flash it in TWRP over LineageOS 14.1 + Magisk (see docs/phase-5-package-and-test.md). The
# installer itself is kernel/installer/update-binary.
set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
build_dir="${KERNEL_DIR:-$HOME/android/kernel-v521}-nethunter"
out="$build_dir/out"
release=$(cat "$out/include/config/kernel.release")
kernel="$out/arch/arm/boot/zImage-dtb"
modules_zip="$repo_dir/downloads/v521-nethunter-modules-$release.zip"
[[ -f "$kernel" ]] || { echo "No $kernel: run build-kernel.sh --nethunter first" >&2; exit 1; }
[[ -f "$modules_zip" ]] || { echo "No $(basename "$modules_zip"): run make-modules-zip.sh first" >&2; exit 1; }

# The module zip must come from this same build: the kernel loads only modules signed by its key.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
python3 -I - "$modules_zip" "$stage/module" <<'PY'
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])
PY
rm -rf "$stage/module/META-INF" "$stage/module/customize.sh"
[[ "$(cat "$stage/module/kernel.release")" == "$release" ]] || { echo "modules zip is for another kernel release" >&2; exit 1; }
for ko in "$stage"/module/system/lib/modules/*.ko; do
  built="$out/modules-staging/lib/modules/$release/$(cd "$out/modules-staging/lib/modules/$release" && find . -name "$(basename "$ko")" | head -n 1)"
  cmp -s "$ko" "$built" || { echo "$(basename "$ko") in the modules zip differs from this build: rerun make-modules-zip.sh" >&2; exit 1; }
done

mkdir -p "$stage/META-INF/com/google/android"
cp "$repo_dir/kernel/installer/update-binary" "$stage/META-INF/com/google/android/update-binary"
echo "#dummy: the installer is update-binary" > "$stage/META-INF/com/google/android/updater-script"
cp "$kernel" "$stage/zImage-dtb"
cp "$stage/module/THIRD-PARTY.txt" "$stage/THIRD-PARTY.txt"
echo "$release" > "$stage/release"

zip_name="v521-nethunter-installer-$release.zip"
rm -f "$repo_dir/downloads/$zip_name"
python3 -I - "$stage" "$repo_dir/downloads/$zip_name" <<'PY'
import os, sys, zipfile
root, dest = sys.argv[1], sys.argv[2]
files = []
for d, _, fs in os.walk(root):
    for f in fs:
        files.append(os.path.relpath(os.path.join(d, f), root))
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED) as z:
    for rel in sorted(files):
        info = zipfile.ZipInfo(rel.replace(os.sep, "/"), date_time=(2020, 1, 1, 0, 0, 0))
        info.external_attr = (0o755 if rel.endswith((".sh", "update-binary")) else 0o644) << 16
        info.compress_type = zipfile.ZIP_DEFLATED
        with open(os.path.join(root, rel), "rb") as fh:
            z.writestr(info, fh.read())
PY
( cd "$repo_dir/downloads" && sha256sum "$zip_name" | tee "$zip_name.sha256" )
echo "== kernel: $(md5sum < "$kernel" | cut -d' ' -f1) ($(stat -c %s "$kernel") bytes), release $release"
echo "== done: downloads/$zip_name"
