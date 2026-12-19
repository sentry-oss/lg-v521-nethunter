#!/usr/bin/env python3
"""Extract the kernel from the boot.img inside the LineageOS 14.1 zip for the V521.

Before writing anything, it checks that the boot image header matches the values in
twrp/device/lge/v521/BoardConfig.mk, so a TWRP image is never packed with wrong offsets.

Usage: extract_kernel.py LINEAGE_ZIP OUTPUT_KERNEL
"""
import struct
import sys
import zipfile

EXPECTED = {"page_size": 2048, "base": 0x80000000, "ramdisk_offset": 0x01000000, "tags_offset": 0x100}
CMDLINE_PREFIX = ("androidboot.hardware=qcom msm_rtb.filter=0x237 ehci-hcd.park=3 "
                  "androidboot.bootdevice=7824900.sdhci lpm_levels.sleep_disabled=1")


def main(zip_path, out_path):
    boot = zipfile.ZipFile(zip_path).read("boot.img")
    magic, ksz, kaddr, _rsz, raddr, _ssz, _saddr, taddr, psz = struct.unpack_from("<8s8I", boot, 0)
    if magic != b"ANDROID!":
        sys.exit("boot.img: not an Android boot image")
    base = kaddr - 0x8000
    got = {"page_size": psz, "base": base, "ramdisk_offset": raddr - base, "tags_offset": taddr - base}
    cmdline = boot[64:576].split(b"\0", 1)[0].decode()
    bad = {k: (hex(v), hex(EXPECTED[k])) for k, v in got.items() if v != EXPECTED[k]}
    if bad or not cmdline.startswith(CMDLINE_PREFIX):
        sys.exit("boot.img header differs from BoardConfig.mk: {} cmdline={!r}".format(bad, cmdline))
    with open(out_path, "wb") as fh:
        fh.write(boot[psz:psz + ksz])
    print("kernel: {} bytes -> {} (boot image header matches BoardConfig.mk)".format(ksz, out_path))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
