#!/usr/bin/env bash
# Package the NetHunter kernel's USB Wi-Fi, mac80211 and Bluetooth modules, plus the firmware they
# ask for, as a Magisk module that loads them at boot.
#
#   bash kernel/build-kernel.sh --nethunter    # first
#   bash kernel/make-modules-zip.sh
#
# Output: downloads/v521-nethunter-modules-<kernel release>.zip and a .sha256 beside it.
# Install it on the tablet with `su -c magisk --install-module <zip>` (or from the Magisk app)
# together with the matching kernel: the modules are signed with that build's key, and the kernel
# refuses modules signed by any other build (CONFIG_MODULE_SIG_FORCE). service.sh checks
# `uname -r` and loads nothing if the release differs.
#
# Firmware comes from linux-firmware at the tag below and must match kernel/firmware.sha256; the
# files are downloaded at build time, never committed.
set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
build_dir="${KERNEL_DIR:-$HOME/android/kernel-v521}-nethunter"
out="$build_dir/out"
release=$(cat "$out/include/config/kernel.release")
mods="$out/modules-staging/lib/modules/$release"
[[ -f "$mods/modules.dep" ]] || { echo "No modules for $release; run build-kernel.sh --nethunter first" >&2; exit 1; }

fw_tag=20261124
fw_url="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain"
fw_pins="$repo_dir/kernel/firmware.sha256"
fw_cache="${FIRMWARE_CACHE:-$HOME/android/linux-firmware-$fw_tag}"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mod="$stage/module"
mkdir -p "$mod/system/lib/modules" "$mod/system/etc/firmware" "$mod/META-INF/com/google/android"

# The modules this package is for: everything under these folders (the NetHunter additions).
python3 -I - "$mods" "$mod" <<'PY'
import os, sys
mods, mod = sys.argv[1], sys.argv[2]
wanted = ("kernel/net/mac80211/", "kernel/drivers/net/wireless/", "kernel/drivers/bluetooth/")
deps = {}
for line in open(os.path.join(mods, "modules.dep")):
    path, _, rest = line.strip().partition(":")
    deps[path] = rest.split()
chosen = [p for p in deps if p.startswith(wanted)]
order, seen = [], set()
def visit(p):
    if p in seen:
        return
    seen.add(p)
    for d in deps.get(p, []):
        visit(d)
    order.append(p)
for p in sorted(chosen):
    visit(p)
names = [os.path.basename(p) for p in order]
assert len(names) == len(set(names)), "two modules share a file name"
with open(os.path.join(mod, "load-order.txt"), "w") as f:
    for p in order:
        os.link(os.path.join(mods, p), os.path.join(mod, "system/lib/modules", os.path.basename(p)))
        f.write(os.path.basename(p) + "\n")
print("== %d modules, load order:" % len(order))
for n in names:
    print("   " + n)
PY

# Firmware each module declares (MODULE_FIRMWARE), fetched and checked against the pins.
mapfile -t fw_names < <(for k in "$mod"/system/lib/modules/*.ko; do /sbin/modinfo -F firmware "$k"; done | sort -u)
echo "== firmware the modules ask for: ${#fw_names[@]}"
mkdir -p "$fw_cache"
for name in "${fw_names[@]}"; do
  pin=$(awk -v n="$name" '$1 !~ /^#/ && $2 == n { print $1, $3 }' "$fw_pins")
  [[ -n "$pin" ]] || { echo "No pin for firmware '$name' in $fw_pins" >&2; exit 1; }
  read -r sum src <<<"$pin"
  if [[ "$sum" == "-" ]]; then echo "   $name: not in linux-firmware, skipped (see $(basename "$fw_pins"))"; continue; fi
  cached="$fw_cache/$src"
  if [[ ! -f "$cached" ]] || ! echo "$sum  $cached" | sha256sum -c --quiet - 2>/dev/null; then
    mkdir -p "$(dirname "$cached")"
    curl -fsSL -o "$cached" "$fw_url/$src?h=$fw_tag"
  fi
  echo "$sum  $cached" | sha256sum -c --quiet - || { echo "SHA-256 mismatch for $src" >&2; exit 1; }
  mkdir -p "$(dirname "$mod/system/etc/firmware/$name")"
  cp "$cached" "$mod/system/etc/firmware/$name"
  echo "   $name <- linux-firmware $fw_tag:$src"
done

# The firmware licences (and linux-firmware's WHENCE, which says which file is under which).
mkdir -p "$mod/licenses"
while read -r sum name src; do
  cached="$fw_cache/$src"
  if [[ ! -f "$cached" ]] || ! echo "$sum  $cached" | sha256sum -c --quiet - 2>/dev/null; then
    mkdir -p "$(dirname "$cached")"
    curl -fsSL -o "$cached" "$fw_url/$src?h=$fw_tag"
  fi
  echo "$sum  $cached" | sha256sum -c --quiet - || { echo "SHA-256 mismatch for $src" >&2; exit 1; }
  cp "$cached" "$mod/licenses/${name#licence:}"
done < <(grep -E '^[0-9a-f]{64}[[:space:]]+licence:' "$fw_pins")
echo "== licences: $(ls "$mod/licenses" | tr '\n' ' ')"

# The NetHunter Store's privileged extension, as a privileged system app. Kali's NetHunter module
# installs it with the package manager, as a normal app, so Android never grants it
# INSTALL_PACKAGES and the Store cannot install anything ("privileged permission not granted").
# Android 7.1 grants priv-app permissions without a whitelist. Taken from the pinned NetHunter zip.
read -r _ nh_name nh_sum _ < <(grep -E '^nethunter-armhf[[:space:]]' "$repo_dir/manifest/downloads.txt")
nh_zip=""
for c in "$repo_dir/downloads/nethunter/$nh_name" "$repo_dir/downloads/$nh_name"; do
  [[ -f "$c" ]] && { nh_zip=$c; break; }
done
[[ -n "$nh_zip" ]] || { echo "Missing $nh_name: run scripts/fetch.sh nethunter-armhf" >&2; exit 1; }
echo "$nh_sum  $nh_zip" | sha256sum -c --quiet - || { echo "SHA-256 mismatch: $nh_zip" >&2; exit 1; }
priv="$mod/system/priv-app/NetHunterStorePrivilegedExtension"
mkdir -p "$priv"
python3 -I - "$nh_zip" "$priv/NetHunterStorePrivilegedExtension.apk" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z, open(sys.argv[2], "wb") as out:
    out.write(z.read("data/app/NetHunterStorePrivilegedExtension.apk"))
PY
echo "== priv-app: NetHunterStorePrivilegedExtension.apk <- $nh_name"

echo "$release" > "$mod/kernel.release"
cat > "$mod/THIRD-PARTY.txt" <<EOF
What is in this zip, and where its source and licences are

Kernel modules (system/lib/modules/*.ko), and the kernel in the installer zip: Linux 3.10,
GPL-2.0. Built from LineageOS's android_kernel_lge_msm8952 (branch cm-14.1, commit
180bd0fe2c182e957310be96d44478254e763d3f) with Kali NetHunter kernel-builder patches (commit
e49544f3dea44724f354aa6fce76a59e781b18e7) and this project's patches, release $release.
The complete source of this build is published next to this zip as
linux-$release-source.tar.xz, and kernel/build-kernel.sh --nethunter in
https://github.com/sentry-oss/lg-v521-nethunter rebuilds it.

Firmware (system/etc/firmware): from linux-firmware, tag $fw_tag
(https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git), redistributable
under the licences in licenses/. licenses/WHENCE says which file is under which licence.

NetHunter Store Privileged Extension (system/priv-app): from Kali NetHunter 2026.3
($nh_name), unchanged. GPL-3.0; source: https://gitlab.com/kalilinux/nethunter/apps
EOF
cat > "$mod/module.prop" <<EOF
id=v521-nethunter-modules
name=V521 NetHunter kernel modules
version=$release
versionCode=$(date -u +%Y%m%d)
author=lg-v521-nethunter project
description=USB Wi-Fi (rtl88xxau, rtl8xxxu, ath9k_htc, rt2800usb, rtl8187) with monitor mode and injection, mac80211, USB Bluetooth, and the NetHunter Store privileged extension. Modules load only on kernel $release.
EOF

cat > "$mod/service.sh" <<'EOF'
#!/system/bin/sh
# Load the NetHunter modules at boot, in dependency order, if this is the kernel they were built for.
MODDIR=${0%/*}
LOG=$MODDIR/load.log
want=$(cat "$MODDIR/kernel.release")
have=$(uname -r)
if [ "$have" != "$want" ]; then
  echo "running kernel $have, modules are for $want: nothing loaded" > "$LOG"
  exit 0
fi
echo "kernel $have" > "$LOG"
while read -r m; do
  if grep -q "^${m%.ko} " /proc/modules; then echo "already loaded $m" >> "$LOG"; continue; fi
  if insmod "$MODDIR/system/lib/modules/$m" >> "$LOG" 2>&1; then echo "loaded $m" >> "$LOG"; else echo "FAILED $m" >> "$LOG"; fi
done < "$MODDIR/load-order.txt"
EOF

cat > "$mod/customize.sh" <<'EOF'
# Runs while Magisk installs the module.
want=$(cat "$MODPATH/kernel.release")
ui_print "- Modules for kernel $want"
[ "$(uname -r)" = "$want" ] || ui_print "! Running kernel is $(uname -r): the modules load only after you flash kernel $want"
set_perm_recursive "$MODPATH/system/lib/modules" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/etc/firmware" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/priv-app" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
EOF

# Magisk's standard module installer.
cat > "$mod/META-INF/com/google/android/update-binary" <<'EOF'
#!/sbin/sh
umask 022
ui_print() { echo "$1"; }
require_new_magisk() { ui_print "! Magisk v20.4 or newer is needed"; exit 1; }
OUTFD=$2
ZIPFILE=$3
mount /data 2>/dev/null
[ -f /data/adb/magisk/util_functions.sh ] || require_new_magisk
. /data/adb/magisk/util_functions.sh
[ $MAGISK_VER_CODE -lt 20400 ] && require_new_magisk
install_module
exit 0
EOF
echo "#MAGISK" > "$mod/META-INF/com/google/android/updater-script"

mkdir -p "$repo_dir/downloads"
zip_name="v521-nethunter-modules-$release.zip"
rm -f "$repo_dir/downloads/$zip_name"
# Fixed timestamps and order, so the same inputs give the same zip.
python3 -I - "$mod" "$repo_dir/downloads/$zip_name" <<'PY'
import os, sys, zipfile
root, dest = sys.argv[1], sys.argv[2]
files = []
for d, _, fs in os.walk(root):
    for f in fs:
        files.append(os.path.relpath(os.path.join(d, f), root))
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED) as z:
    for rel in sorted(files):
        info = zipfile.ZipInfo(rel.replace(os.sep, "/"), date_time=(2020, 1, 1, 0, 0, 0))
        info.external_attr = (0o755 if rel.endswith(".sh") or rel.endswith("update-binary") else 0o644) << 16
        info.compress_type = zipfile.ZIP_DEFLATED
        with open(os.path.join(root, rel), "rb") as fh:
            z.writestr(info, fh.read())
PY
( cd "$repo_dir/downloads" && sha256sum "$zip_name" | tee "$zip_name.sha256" )
echo "== done: downloads/$zip_name"
