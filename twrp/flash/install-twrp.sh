#!/usr/bin/env bash
# Write a TWRP image to an LG G Pad X 8.0 (V521) on stock V52120f with recowvery, then reboot
# straight into it. Every step is checked; the script stops at the first failure, and nothing is
# written to a partition unless the checks before it passed. Procedure and background:
# docs/install-twrp-recowvery.md.
#
#   sudo bash twrp/flash/install-twrp.sh downloads/twrp-<version>-v521-<date>.img [--permissive-boot]
#
# Needs: Linux adb with the tablet on USB debugging (in WSL: attach it with usbipd-win), and the
# 32-bit recowvery binaries from twrp/build-recowvery.sh (default ~/recowvery-v521 of the user who
# ran sudo; override with RECOWVERY_OUT).
#
# Stages: 1 swap applypatch + app_process32 in memory, so the stock flash_recovery service writes
# recowvery's permissive boot image to the recovery partition; 2 reboot into it (SELinux
# permissive); 3 swap run-as for a root shell; [4 --permissive-boot: write that permissive image to
# the boot partition too, after checking it is LG's stock boot]; 5 write TWRP, read it back, reboot.
# If the tablet's normal boot is already permissive (after --permissive-boot), stages 1-2 are skipped.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
img="${1:-}"; mode="${2:-}"
[[ -f "$img" ]] || { echo "usage: install-twrp.sh TWRP_IMAGE [--permissive-boot]" >&2; exit 2; }
home_of_caller=$(getent passwd "${SUDO_USER:-$USER}" | cut -d: -f6)
bin="${RECOWVERY_OUT:-$home_of_caller/recowvery-v521}"
for b in dirtycow recowvery-applypatch recowvery-app_process32 recowvery-run-as; do
  [[ -f "$bin/$b" ]] || { echo "Missing $bin/$b. Run twrp/build-recowvery.sh first." >&2; exit 2; }
done
img_md5=$(md5sum "$img" | cut -c1-32)

t() { date +%T; }
die() { echo "$(t) STOP: $*"; exit 1; }
state() { adb devices | sed 1d | awk 'NF{print $2}'; }
waitadb() { for _ in $(seq 1 "$1"); do [[ "$(state)" == device ]] && return 0; sleep 5; done; return 1; }
sh_dev() { adb shell "$1" | tr -d '\r'; }
# swapped TARGET REPLACEMENT: is TARGET's in-memory content now REPLACEMENT (first N bytes)?
swapped() {
  local n; n=$(stat -c %s "$bin/$2")
  [[ "$(sh_dev "dd if=$1 bs=$n count=1 2>/dev/null | md5sum" | cut -c1-32)" == "$(md5sum "$bin/$2" | cut -c1-32)" ]]
}
cow() {   # cow TARGET REPLACEMENT: start dirtycow detached and wait until the swap shows
  sh_dev "cd /data/local/tmp && (nohup ./dirtycow $1 $2 > /dev/null 2>&1 &)" >/dev/null
  for _ in $(seq 1 120); do swapped "$1" "$2" && return 0; sleep 5; done
  return 1
}
asroot() {
  adb shell "/system/bin/run-as exec /system/bin/sh $1" 2>&1 | tr -d '\r' |
    grep -vE '^(Welcome to recowvery|------------|Current uid|Setting capabilities|Attempting to escalate|We have root access|Executing:|Warning: setcon)'
}

waitadb 1 || die "no adb device (USB debugging on, tablet attached?)"
[[ "$(sh_dev 'getprop ro.lge.swversion')" == V52120f ]] || die "tablet is not on V52120f"

echo "$(t) [prep] staging files"
adb push "$bin/dirtycow" "$bin/recowvery-applypatch" "$bin/recowvery-app_process32" "$bin/recowvery-run-as" \
  "$here/flash_twrp.sh" "$here/boot_permissive.sh" /data/local/tmp/ >/dev/null || die "push"
adb push "$img" /data/local/tmp/twrp.img >/dev/null || die "push image"
sh_dev "chmod 0755 /data/local/tmp/dirtycow /data/local/tmp/recowvery-*; chmod 0644 /data/local/tmp/twrp.img" >/dev/null
[[ "$(sh_dev 'md5sum /data/local/tmp/twrp.img' | cut -c1-32)" == "$img_md5" ]] || die "image md5 on tablet"
echo "$(t) [prep] TWRP image on tablet verified ($img_md5)"

if [[ "$(sh_dev getenforce)" != Permissive ]]; then
  echo "$(t) [1] swapping applypatch, then app_process32 (the UI restarts)"
  cow /system/bin/applypatch recowvery-applypatch || die "applypatch swap did not take (is this V52120f?)"
  sh_dev "cd /data/local/tmp && (nohup ./dirtycow /system/bin/app_process32 recowvery-app_process32 > /dev/null 2>&1 &)" >/dev/null
  ok=0
  for _ in $(seq 1 72); do
    if [[ "$(state)" == device ]] && adb logcat -d -s recowvery 2>/dev/null | grep -q "flashed to .* successfully"; then ok=1; break; fi
    sleep 5
  done
  (( ok )) || die "recowvery did not report success"
  echo "$(t) [1] permissive image written to the recovery partition"
  echo "$(t) [2] rebooting into it"
  adb reboot recovery; sleep 20
  waitadb 60 || die "adb did not come back (if Windows lost the tablet, pick File transfer on it)"
  sleep 5
  [[ "$(sh_dev getenforce)" == Permissive ]] || die "not permissive after reboot"
  echo "$(t) [2] permissive"
else
  echo "$(t) [1-2] normal boot is already permissive; skipping"
fi

echo "$(t) [3] swapping run-as"
cow /system/bin/run-as recowvery-run-as || die "run-as swap did not take"
[[ "$(sh_dev '/system/bin/run-as exec /system/bin/id -u' 2>/dev/null | tail -1)" == 0 ]] || die "no root"
echo "$(t) [3] root OK"

if [[ "$mode" == --permissive-boot ]]; then
  echo "$(t) [4] boot partition: check it is LG stock, keep a copy, write the permissive boot"
  out=$(asroot /data/local/tmp/boot_permissive.sh); echo "$out"
  grep -q "stock boot verified" <<<"$out" || die "boot partition check failed (nothing written)"
  grep -q "flashed to /dev/block/bootdevice/by-name/boot successfully" <<<"$out" || die "boot write not confirmed"
  adb pull /data/local/boot-hdr.bin /tmp/v521-boot-hdr.bin >/dev/null
  python3 -I -c 'import sys; c=open("/tmp/v521-boot-hdr.bin","rb").read()[64:576].split(b"\0")[0].decode(); print("new boot cmdline:", c); sys.exit(0 if "androidboot.selinux=permissive" in c else 1)' ||
    die "boot header is not permissive - not rebooting"
  adb pull /data/local/boot-stock.img ./v521-20f-boot-stock.img >/dev/null && echo "$(t) [4] stock boot copy: ./v521-20f-boot-stock.img"
fi

echo "$(t) [5] writing TWRP"
for _ in $(seq 1 24); do [[ "$(sh_dev 'getprop init.svc.flash_recovery')" == running ]] || break; sleep 5; done
out=$(asroot "/data/local/tmp/flash_twrp.sh /data/local/tmp/twrp.img $img_md5"); echo "$out"
grep -q "TWRP WRITTEN OK" <<<"$out" || die "TWRP write not verified - not rebooting"
echo "$(t) [5] verified - rebooting straight into TWRP (do not boot Android first)"
adb reboot recovery
