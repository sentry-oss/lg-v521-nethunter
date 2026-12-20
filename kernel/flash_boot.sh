#!/system/bin/sh
# Runs ON THE TABLET as root (TWRP's adb shell, or `su` in Android): write a boot image to the
# V521's boot partition, with checks before and after. Nothing is written unless every check passes.
#
#   sh flash_boot.sh IMAGE IMAGE_MD5 RECOVERY_MD5 RECOVERY_SIZE
#
# RECOVERY_MD5 and RECOVERY_SIZE describe the TWRP image on the recovery partition (md5sum and size
# of the .img you flashed there). The script refuses to touch boot unless that TWRP is in place,
# because TWRP is the only way back if the new kernel does not boot: this bootloader has no
# `fastboot flash` or `fastboot boot`. Keep a copy of the current boot image off the tablet first.
IMG=$1; WANT=$2; REC_MD5=$3; REC_SIZE=$4
BLK=/dev/block/bootdevice/by-name/boot
REC=/dev/block/bootdevice/by-name/recovery

[ -n "$IMG" ] && [ -n "$WANT" ] && [ -n "$REC_MD5" ] && [ -n "$REC_SIZE" ] ||
  { echo "usage: flash_boot.sh IMAGE IMAGE_MD5 RECOVERY_MD5 RECOVERY_SIZE"; exit 2; }
[ "$(id -u)" = "0" ] || { echo "ABORT: not root"; exit 1; }

tgt=$(readlink -f $BLK); echo "target: $BLK -> $tgt"
case "$tgt" in /dev/block/mmcblk0p*) ;; *) echo "ABORT: unexpected target"; exit 1;; esac
part=${tgt#/dev/block/}
psz=$(( $(cat /sys/class/block/$part/size) * 512 ))

r=$(dd if=$REC bs=512 count=$((REC_SIZE / 512)) 2>/dev/null | md5sum | cut -d' ' -f1)
echo "recovery: $r"
[ "$r" = "$REC_MD5" ] || { echo "ABORT: the expected TWRP is not on recovery, so there is no way back"; exit 1; }

isz=$(stat -c %s $IMG)
[ -n "$isz" ] && [ "$isz" -gt 0 ] || { echo "ABORT: cannot read $IMG"; exit 1; }
[ $((isz % 512)) -eq 0 ] || { echo "ABORT: image size is not a multiple of 512"; exit 1; }
[ "$isz" -le "$psz" ] || { echo "ABORT: image ($isz) is bigger than the partition ($psz)"; exit 1; }
have=$(md5sum $IMG | cut -d' ' -f1); echo "image: $isz bytes md5 $have"
[ "$have" = "$WANT" ] || { echo "ABORT: image md5"; exit 1; }

echo "writing boot..."
dd if=$IMG of=$BLK bs=4096 || { echo "ABORT: dd failed"; exit 1; }
sync
got=$(dd if=$BLK bs=512 count=$((isz / 512)) 2>/dev/null | md5sum | cut -d' ' -f1)
echo "readback md5: $got"
if [ "$got" = "$WANT" ]; then echo "BOOT WRITTEN OK"; else echo "READBACK MISMATCH"; exit 1; fi
