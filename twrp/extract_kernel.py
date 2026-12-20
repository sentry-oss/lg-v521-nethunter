#!/usr/bin/env python3
"""Extract LG's V52120f kernel from the stock recovery image for the TWRP build.

The recovery image comes out of the pinned V52120f KDZ (build-twrp.sh unpacks it with kdztools).
Before writing anything, this checks that:

- the image header matches twrp/device/lge/v521/BoardConfig.mk (page size, base, ramdisk and
  tags offsets, command line), so TWRP is never packed with the wrong layout;
- the kernel is a 32-bit ARM zImage: every V521 kernel, stock and LineageOS, is 32-bit, and a
  TWRP built for arm64 dies with "Kernel panic: No init found";
- the kernel is byte-identical to the one this project's TWRP was tested with.

Usage: extract_kernel.py STOCK_RECOVERY_IMAGE OUTPUT_KERNEL
"""
import hashlib
import struct
import sys

EXPECTED = {"page_size": 2048, "base": 0x80000000, "ramdisk_offset": 0x02000000, "tags_offset": 0x100}
CMDLINE = ("console=ttyHSL0,115200,n8 androidboot.console=ttyHSL0 user_debug=30 msm_rtb.filter=0x237 "
           "ehci-hcd.park=3 androidboot.bootdevice=7824900.sdhci lpm_levels.sleep_disabled=1 earlyprintk "
           "androidboot.hardware=b3 vmalloc=300m")
KERNEL_MD5 = "283b03b91db9da0a434ceb113b5b901c"   # V52120f boot and recovery share this kernel
ZIMAGE_MAGIC = 0x016F2818                          # at offset 0x24 of a 32-bit ARM zImage


def main(img_path, out_path):
    img = open(img_path, "rb").read()
    magic, ksz, kaddr, _rsz, raddr, _ssz, _saddr, taddr, psz = struct.unpack_from("<8s8I", img, 0)
    if magic != b"ANDROID!":
        sys.exit("{}: not an Android boot image".format(img_path))
    base = kaddr - 0x8000
    got = {"page_size": psz, "base": base, "ramdisk_offset": raddr - base, "tags_offset": taddr - base}
    cmdline = img[64:576].split(b"\0", 1)[0].decode()
    bad = {k: (hex(v), hex(EXPECTED[k])) for k, v in got.items() if v != EXPECTED[k]}
    if bad or cmdline != CMDLINE:
        sys.exit("recovery header differs from BoardConfig.mk: {} cmdline={!r}".format(bad, cmdline))
    kernel = img[psz:psz + ksz]
    if struct.unpack_from("<I", kernel, 0x24)[0] != ZIMAGE_MAGIC:
        sys.exit("kernel is not a 32-bit ARM zImage")
    md5 = hashlib.md5(kernel).hexdigest()
    if md5 != KERNEL_MD5:
        sys.exit("kernel md5 {} is not the tested V52120f kernel ({})".format(md5, KERNEL_MD5))
    with open(out_path, "wb") as fh:
        fh.write(kernel)
    print("kernel: {} bytes, 32-bit zImage, md5 {} -> {}".format(ksz, md5, out_path))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
