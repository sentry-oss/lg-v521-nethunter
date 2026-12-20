#!/system/bin/sh
# Runs ON THE TABLET as recowvery root (see install-twrp.sh): write a TWRP image to the V521's
# recovery partition, with checks before and after. Nothing is written unless every check passes.
#
#   sh flash_twrp.sh /data/local/tmp/twrp.img <md5 of the image>
#
# recowvery's root keeps only CAP_SETUID/CAP_SETGID, so it cannot override file permissions: keep
# the image in /data/local/tmp (world-readable), not on /sdcard.
IMG=$1
WANT_MD5=$2
BLK=/dev/block/bootdevice/by-name/recovery

[ -n "$IMG" ] && [ -n "$WANT_MD5" ] || { echo "usage: flash_twrp.sh IMAGE MD5"; exit 2; }
echo "uid: $(id -u)  selinux: $(getenforce)"
[ "$(id -u)" = "0" ] || { echo "ABORT: not root"; exit 1; }

tgt=$(readlink -f $BLK); echo "target: $BLK -> $tgt"
case "$tgt" in /dev/block/mmcblk0p*) ;; *) echo "ABORT: unexpected target"; exit 1;; esac
part=${tgt#/dev/block/}

isz=$(stat -c %s $IMG); psz=$(( $(cat /sys/class/block/$part/size) * 512 ))
echo "image: $isz bytes   partition: $psz bytes"
[ -n "$isz" ] && [ "$isz" -gt 0 ] || { echo "ABORT: cannot read $IMG"; exit 1; }
[ $((isz % 512)) -eq 0 ] || { echo "ABORT: image size is not a multiple of 512"; exit 1; }
[ "$psz" -ge "$isz" ] || { echo "ABORT: partition too small"; exit 1; }

have=$(md5sum $IMG | cut -d' ' -f1); echo "image md5: $have"
[ "$have" = "$WANT_MD5" ] || { echo "ABORT: image md5"; exit 1; }

# Stock install-recovery.sh rewrites the recovery partition at boot; never race it.
svc=$(getprop init.svc.flash_recovery); echo "stock flash_recovery service: ${svc:-not started}"
[ "$svc" = "running" ] && { echo "ABORT: stock flash_recovery is running"; exit 1; }

echo "writing TWRP..."
dd if=$IMG of=$BLK bs=4096 || { echo "ABORT: dd failed"; exit 1; }
sync
got=$(dd if=$BLK bs=512 count=$((isz / 512)) 2>/dev/null | md5sum | cut -d' ' -f1)
echo "readback md5: $got"
if [ "$got" = "$WANT_MD5" ]; then echo "TWRP WRITTEN OK"; else echo "READBACK MISMATCH"; exit 1; fi
