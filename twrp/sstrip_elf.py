#!/usr/bin/env python3
"""Trim an ELF executable to the bytes its program headers load (what `sstrip` does).

recowvery replaces stock binaries in place and cannot make a file larger, so its replacements
must not be bigger than the files they replace. The V521's stock /system/bin/run-as (17,944
bytes on V52120n) is smaller than the 32-bit recowvery-run-as the build produces (18,020).

Everything past the last loadable segment is build metadata: .comment, the linker version note,
.ARM.attributes, .gnu_debuglink, the section-name table and the section header table. The kernel
and Android's linker load an executable from its program headers only, so this script cuts the
file where the last segment ends and clears the section-header fields in the ELF header. Code
and data are not touched.

    python3 -I twrp/sstrip_elf.py <file> [<file> ...]
"""
import struct
import sys


def trim(path):
    with open(path, "rb") as f:
        data = bytearray(f.read())
    if data[:4] != b"\x7fELF":
        raise SystemExit(f"{path}: not an ELF file")

    is64 = {1: False, 2: True}.get(data[4])
    endian = {1: "<", 2: ">"}.get(data[5])
    if is64 is None or endian is None:
        raise SystemExit(f"{path}: unknown ELF class or byte order")

    if is64:
        phoff, shoff = struct.unpack_from(endian + "QQ", data, 0x20)
        ehsize, phentsize, phnum = struct.unpack_from(endian + "HHH", data, 0x34)
        shoff_at, shoff_fmt, shnum_at = 0x28, "Q", 0x3C
        ph_fmt, ph_offset_at = "QQQQ", 8     # p_offset, p_vaddr, p_paddr, p_filesz
    else:
        phoff, shoff = struct.unpack_from(endian + "II", data, 0x1C)
        ehsize, phentsize, phnum = struct.unpack_from(endian + "HHH", data, 0x28)
        shoff_at, shoff_fmt, shnum_at = 0x20, "I", 0x30
        ph_fmt, ph_offset_at = "IIII", 4

    end = max(ehsize, phoff + phentsize * phnum)
    for i in range(phnum):
        p_offset, _vaddr, _paddr, p_filesz = struct.unpack_from(
            endian + ph_fmt, data, phoff + i * phentsize + ph_offset_at)
        end = max(end, p_offset + p_filesz)

    if end > len(data):
        raise SystemExit(f"{path}: program headers point past the end of the file")

    old = len(data)
    del data[end:]
    struct.pack_into(endian + shoff_fmt, data, shoff_at, 0)      # e_shoff
    struct.pack_into(endian + "HH", data, shnum_at, 0, 0)        # e_shnum, e_shstrndx
    with open(path, "wb") as f:
        f.write(data)
    print(f"{path}: {old} -> {end} bytes")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    for p in sys.argv[1:]:
        trim(p)
