#!/bin/bash
# Check a USB Wi-Fi adapter on the V521: monitor mode and packet injection, aimed ONLY at the access
# point the tablet's own Wi-Fi (wlan0) is connected to, which should be yours.
#
# Runs inside the Kali chroot as root, with the adapter up as wlan1 (adapter in the top USB port,
# no PC cable in the micro-USB port; the two share one controller). Needs: apt install iw
# aircrack-ng. From a PC:
#
#   adb push nethunter/wifi-selftest.sh /data/local/tmp/
#   adb shell su -c "cp /data/local/tmp/wifi-selftest.sh /data/local/nhsystem/kali-armhf/root/ &&
#     chroot /data/local/nhsystem/kali-armhf /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root /bin/bash /root/wifi-selftest.sh"
#
# Prints no MAC addresses or network names. Leaves wlan1 in managed mode.
set -u
IF=${1:-wlan1}
mask() { sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g'; }

[ -d "/sys/class/net/$IF" ] || { echo "No $IF: is the adapter in the top port, with no PC cable?"; exit 1; }
link=$(iw dev wlan0 link)
bssid=$(echo "$link" | sed -n 's/^Connected to \([0-9a-f:]*\).*/\1/p')
freq=$(echo "$link" | sed -n 's/.*freq: \([0-9]*\).*/\1/p')
ssid=$(echo "$link" | sed -n 's/.*SSID: \(.*\)$/\1/p')
[ -n "$bssid" ] && [ -n "$freq" ] || { echo "wlan0 is not connected to an access point"; exit 1; }
echo "own access point on $freq MHz (address and name not shown)"

ip link set "$IF" down
iw dev "$IF" set type monitor || iwconfig "$IF" mode monitor
ip link set "$IF" up
iw dev "$IF" set freq "$freq" || echo "could not set $freq MHz"
iw dev "$IF" info | grep -E "type|channel" | mask
a=$(cat "/sys/class/net/$IF/statistics/rx_packets"); sleep 5; b=$(cat "/sys/class/net/$IF/statistics/rx_packets")
echo "monitor mode: $((b - a)) frames received in 5 s"

echo "injection test (aireplay-ng -9) against your own access point only:"
out=$(timeout 60 aireplay-ng -9 -e "$ssid" -a "$bssid" "$IF" 2>&1)
echo "$out" | grep -E "Injection is working|No Answer|Found [0-9]+ AP|Ping|ERROR|failed" | mask | grep -v -F "$ssid"
echo "$out" | grep -o -E "[0-9]+/[0-9]+: +[0-9]+%" | tail -n 1

ip link set "$IF" down; iw dev "$IF" set type managed; ip link set "$IF" up
echo "$IF back in managed mode"
