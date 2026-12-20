#!/system/bin/sh
# Runs ON THE TABLET as root. Points the NetHunter app at the 32-bit Kali chroot.
#
#   adb push nethunter/fix_chroot_arch.sh /data/local/tmp/
#   adb shell su -c "sh /data/local/tmp/fix_chroot_arch.sh"
#
# The generic armhf installer unpacks Kali to /data/local/nhsystem/kali-armhf, but the NetHunter app
# (2026.3) assumes arm64 on the V521's 64-bit-capable chip, saves chroot_arch=kali-arm64, and reports
# "Not yet installed!". Do not let it download a chroot: an arm64 Kali cannot run on this 32-bit
# kernel. This stops the app, keeps a copy of its settings, and changes only those two values.
P=/data/data/com.offsec.nethunter/shared_prefs/com.offsec.nethunter.xml

[ "$(id -u)" = "0" ] || { echo "ABORT: run as root (su -c)"; exit 1; }
[ -d /data/local/nhsystem/kali-armhf/usr/bin ] || { echo "ABORT: no chroot at /data/local/nhsystem/kali-armhf"; exit 1; }
[ -f "$P" ] || { echo "ABORT: open the NetHunter app once first, so it saves its settings"; exit 1; }

am force-stop com.offsec.nethunter
cp -p "$P" /data/local/tmp/com.offsec.nethunter.xml.bak
sed -e 's#"chroot_arch">kali-arm64<#"chroot_arch">kali-armhf<#' \
    -e 's#"chroot_path">/data/local/nhsystem/kali-arm64<#"chroot_path">/data/local/nhsystem/kali-armhf<#' \
    "$P" > /data/local/tmp/nhprefs.new
cat /data/local/tmp/nhprefs.new > "$P"      # rewrite in place: keeps owner, mode and SELinux label
rm /data/local/tmp/nhprefs.new
grep -E '"chroot_(arch|path)"' "$P"
echo "Done. Reopen NetHunter -> Kali Chroot Manager -> Start."
