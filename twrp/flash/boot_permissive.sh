#!/system/bin/sh
# Runs ON THE TABLET as recowvery root (install-twrp.sh --permissive-boot). Optional.
# Checks that the boot partition is LG's stock V52120f boot, by the SHA-1 that 20f's own
# /system/bin/install-recovery.sh uses for it, keeps a copy, then writes recowvery's permissive
# boot image to it. Afterwards every normal boot is SELinux permissive: root takes seconds, and the
# previous boot's kernel log (/sys/fs/pstore/console-ramoops-0) is readable, which is how a failing
# TWRP was diagnosed. Installing LineageOS replaces the boot partition anyway.
B=/dev/block/bootdevice/by-name/boot
STOCK_SHA1=3269eb25e96906e0ca38d225f64fa6c9c0b3d083   # 20f install-recovery.sh: boot:14423252:<sha1>
N=14423252                                           # = 7042 x 2048 + 1236

echo "uid: $(id -u)  selinux: $(getenforce)  boot: $(readlink -f $B)"
[ "$(id -u)" = "0" ] || { echo "ABORT: not root"; exit 1; }
command -v sha1sum >/dev/null || { echo "ABORT: no sha1sum"; exit 1; }

# /data/local is root-owned, so recowvery's limited root can write there (recowvery uses it too).
{ dd if=$B bs=2048 count=7042 2>/dev/null; dd if=$B bs=1 skip=14422016 count=1236 2>/dev/null; } > /data/local/boot-stock.img
chmod 0644 /data/local/boot-stock.img
have=$(sha1sum /data/local/boot-stock.img | cut -d' ' -f1)
echo "boot sha1 (first $N bytes): $have"
[ "$have" = "$STOCK_SHA1" ] || { echo "ABORT: boot partition is not LG's stock 20f boot"; exit 1; }
echo "stock boot verified; copy at /data/local/boot-stock.img"

/data/local/tmp/recowvery-applypatch boot
echo "recowvery-applypatch exit: $?"

dd if=$B bs=2048 count=1 2>/dev/null > /data/local/boot-hdr.bin
chmod 0644 /data/local/boot-hdr.bin
