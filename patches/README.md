# Patches

Fixes needed to build LineageOS 14.1 or the NetHunter kernel for the V521 on current toolchains,
and to third-party tools this project uses.

One change per `.patch` file, named after the target tree and what it fixes, for example
`kernel-msm8952-0001-fix-gcc-warning-as-error.patch`. Explain in the patch header (or commit
message) why the patch is needed and which phase uses it.

| Patch | Applies to | Why |
|---|---|---|
| [`kdztools-undz-pad-warning.patch`](kdztools-undz-pad-warning.patch) | [kdztools](https://github.com/ehem/kdztools) `4eaa7f7` | `undz.py` refuses the V52120f KDZ because its DZ file header has 2 non-zero bytes in a reserved field. The patch turns that into a warning; chunk MD5/CRC32 checks are unchanged. `twrp/build-twrp.sh` applies it to unpack the stock recovery image (Phase 1). |
| [`rtl88xxau-qcom-cfg80211-del-sta-v2.patch`](rtl88xxau-qcom-cfg80211-del-sta-v2.patch) | Kernel, after Kali's `add-rtl88xxau-5.6.4.2-drivers-3.10.patch` | Qualcomm backported a newer cfg80211 into this 3.10 kernel: `del_station` takes `struct station_del_parameters *` (it defines `CFG80211_DEL_STA_V2`). The driver chose the old `u8 *mac` form from the version number, so the callback had the wrong type, a build error under the MSM forbidden-warning check and a crash risk. Phase 4. |
| [`rtl8xxxu-msm8952-3.10-fixes.patch`](rtl8xxxu-msm8952-3.10-fixes.patch) | Kernel, after Kali's `add-rtl8xxxu-with-rtl8188eus-drivers-3.10.patch` | The backport's `missing.h` redefines `ether_addr_copy()`, which this tree already has; and 3.10's `skb_push()` returns `unsigned char *`, so one assignment needs a cast. Phase 4. |
| [`msm8952-wireless-kconfig-source-ath.patch`](msm8952-wireless-kconfig-source-ath.patch) | Kernel | The MSM tree dropped `source "drivers/net/wireless/ath/Kconfig"`, so `ath9k_htc` (AR9271 / AR7010 USB adapters) could not be enabled. The Makefile line was still there. Phase 4. |
| [`prima-netdev-notifier-own-wiphy-only.patch`](prima-netdev-notifier-own-wiphy-only.patch) | Kernel | Qualcomm's prima Wi-Fi driver handled netdev events for any interface named `wlan*` or `p2p*`, so removing a USB Wi-Fi adapter (`wlan1`) made it abort a scan on the Realtek driver's private data: a kernel oops and a watchdog reset (seen on a V521, 2026-12-20). The patch handles only interfaces on prima's own wiphy. Phase 4/5. |
| [`btusb-reset-param-bool.patch`](btusb-reset-param-bool.patch) | Kernel | `btusb.c` declares `static int reset` but registers it as a `bool` module parameter: a warning upstream, a build error under the MSM forbidden-warning check. Phase 4. |
