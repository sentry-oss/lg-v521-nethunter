#!/bin/bash
# Make a boot image that is the CURRENT boot image (LineageOS + Magisk ramdisk) with only the kernel
# replaced. Header addresses, page size, OS version and patch level, and the command line are
# copied from the current image, and every one is checked afterwards.
#
#   bash kernel/swap_kernel.sh CURRENT_BOOT.img NEW_zImage-dtb OUT.img
#
# CURRENT_BOOT.img: a copy of the tablet's boot partition (dd it to /data/local/tmp as root, then
# adb pull; do not stream it through `adb exec-out su -c`, which corrupts binary data).
# Uses AOSP mkbootimg from the TWRP tree (python2), as synced by twrp/build-twrp.sh.
set -eu
CUR=$1; KERN=$2; OUT=$3
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
MKBOOTIMG=${MKBOOTIMG:-$HOME/android/twrp/system/core/mkbootimg/mkbootimg}

eval "$(python3 -I - "$CUR" "$W/ramdisk" <<'PY'
import struct, sys
d = open(sys.argv[1], "rb").read()
assert d[:8] == b"ANDROID!", "not an Android boot image"
ksz, kaddr, rsz, raddr, ssz, saddr, taddr, page, hv, osv = struct.unpack_from("<10I", d, 8)
assert ssz == 0 and hv == 0, "unexpected second stage or separate device tree"
cmd = d[64:576].split(b"\0")[0].decode()
roff = page * (1 + (ksz + page - 1) // page)
open(sys.argv[2], "wb").write(d[roff:roff + rsz])
base = kaddr - 0x8000
ver, lvl = osv >> 11, osv & 0x7ff
os_version = "%d.%d.%d" % ((ver >> 14) & 0x7f, (ver >> 7) & 0x7f, ver & 0x7f)
os_patch = "%04d-%02d-01" % (2000 + (lvl >> 4), lvl & 0xf)
print('BASE=%#x RAMDISK_OFF=%#x TAGS_OFF=%#x PAGE=%d OSV=%s OSP=%s' % (base, raddr - base, taddr - base, page, os_version, os_patch))
print("CMDLINE='%s'" % cmd)
PY
)"
echo "header: base $BASE ramdisk_offset $RAMDISK_OFF tags_offset $TAGS_OFF page $PAGE os $OSV patch $OSP"
echo "cmdline: $CMDLINE"
python2 "$MKBOOTIMG" --kernel "$KERN" --ramdisk "$W/ramdisk" --cmdline "$CMDLINE" --base "$BASE" \
  --kernel_offset 0x8000 --ramdisk_offset "$RAMDISK_OFF" --tags_offset "$TAGS_OFF" --pagesize "$PAGE" \
  --os_version "$OSV" --os_patch_level "$OSP" -o "$OUT"

python3 -I - "$CUR" "$OUT" "$KERN" <<'PY'
import struct, sys, hashlib
def parts(p):
    d = open(p, "rb").read()
    ksz, kaddr, rsz, raddr, ssz, saddr, taddr, page, hv, osv = struct.unpack_from("<10I", d, 8)
    k = d[page:page + ksz]; roff = page * (1 + (ksz + page - 1) // page)
    return dict(k=k, r=d[roff:roff + rsz], hdr=(kaddr, raddr, taddr, page, osv), cmd=d[64:576], size=len(d))
a, b = parts(sys.argv[1]), parts(sys.argv[2]); kern = open(sys.argv[3], "rb").read()
checks = {"kernel is the new zImage-dtb": b["k"] == kern,
          "ramdisk identical": a["r"] == b["r"],
          "addresses, page size, os version identical": a["hdr"] == b["hdr"],
          "command line identical": a["cmd"] == b["cmd"],
          "fits the 32 MiB boot partition": b["size"] <= 33554432}
for k, v in checks.items(): print("%-46s %s" % (k, "OK" if v else "FAIL"))
print("new image %d bytes, md5 %s" % (b["size"], hashlib.md5(open(sys.argv[2], "rb").read()).hexdigest()))
sys.exit(0 if all(checks.values()) else 1)
PY
