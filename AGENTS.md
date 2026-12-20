# Notes for AI agents reproducing this for someone

You are helping the owner of a T-Mobile LG G Pad X 8.0 (V521) get LineageOS 14.1, root and Kali
NetHunter with this project's kernel onto **their own tablet**. Follow
[docs/quick-path.md](docs/quick-path.md) unless they want to build everything themselves (then
Phases 0 to 5 in the [README](README.md#roadmap)). These notes add what an agent needs on top.

## Ground rules

- **Their device, their networks.** HID and Wi-Fi injection tests only against the user's own
  computer and access point ([`nethunter/wifi-selftest.sh`](nethunter/wifi-selftest.sh) targets
  only the access point the tablet is already connected to).
- **Ask before every irreversible step**, every time: LGUP flash, writing `recovery` or `boot`,
  Format Data, any TWRP wipe, restoring a backup. Say what will be lost. An earlier yes does not
  cover the next write.
- **Back up first.** Before touching `boot`, copy it off the tablet (as root: `dd` to
  `/data/local/tmp`, then `adb pull`; not `adb exec-out su -c dd`, which corrupts binary data).
  Before Format Data, copy the device-unique partitions (they hold the IMEI).
- **Only pinned files.** Download with `scripts/fetch.sh` / `scripts/fetch.ps1` (SHA-256 checked).
  Do not substitute other builds, newer Magisk or other TWRPs.
- **Privacy.** The serial number (in `adb devices`, `getprop`, TWRP backup folder names), IMEI
  (EFS partitions), MAC addresses, Wi-Fi names and LAN addresses are personal data: mask them in
  what you print, never put them in files you create, and keep backups and logs off any public
  place. In this repository, commits go through `tools/pii_scan.py` (see
  [CONTRIBUTING.md](CONTRIBUTING.md)).

## What only the human can do

Tell them exactly what to press, then wait for them:

- **Download mode** (LGUP): power off, hold Volume Up, plug in USB.
- **Recovery by keys:** power off, hold Volume Down + Power, let go of Power for a second when the
  LG logo appears, press it again; on the white *Factory data reset* screen choose **Yes, Yes**.
  Safe only once this project's TWRP is installed (see below). Holding both buttons straight
  through lands in fastboot instead, which is useless here.
- LGUP clicks, driver installs and UAC prompts on Windows.
- Approving **USB debugging** on the tablet, and **Magisk's superuser prompt** (set Magisk's
  request timeout to 60 s first; a missed prompt is saved as "deny").
- Plugging cables and adapters (see the USB note below).

## Facts that cost hours to learn

1. **Everything is 32-bit ARM** (kernel and userspace, stock and LineageOS). A 64-bit TWRP panics
   with "No init found".
2. **The bootloader has no `fastboot flash` or `fastboot boot`** (only `reboot`, `getvar`, lock
   commands). Recovery is written from Android (recowvery on V52120f), later from TWRP.
3. **LG's Factory data reset screen asks recovery to wipe `/data`** (it writes `--wipe_data` to
   `misc`). Stock recovery and most TWRP builds obey; this project's TWRP is built with
   `TW_IGNORE_MISC_WIPE_DATA` and does not.
4. **Magisk 25.2 only.** v31.1's `magiskboot` cannot unpack this tablet's zImage. Never run
   `magisk --sqlite "PRAGMA …"` (it crashed Magisk 25.2's daemon). Decline Magisk updates.
5. **Kernels must be linked with GNU ld**, through the `arm-linux-androidkernel-` tool names. The
   default `arm-linux-androideabi-ld` is gold: the kernel builds, then hangs at the LG logo with no
   log at all. `kernel/build-kernel.sh` refuses gold.
6. **Do not swap this kernel with AnyKernel3 or `magiskboot`.** Current `magiskboot` cannot unpack
   the zImage; Kali's older one re-gzips a replacement zImage inside the old one (unbootable). Use
   [`kernel/installer`](kernel/installer/update-binary), which edits the boot image with `dd`.
7. **Toybox on Android 7 and in this TWRP:** no `head -c`, no `dd conv=notrunc`, and `printf %o`
   prints garbage. Test shell code on the tablet before relying on it.
8. **One USB controller for two ports.** With a PC cable in the micro-USB port at boot, the tablet
   is a USB device (adb, HID) and the full-size top port is off. With an adapter in the top port
   and no cable, it is a USB host; a cable plugged in later only charges. Move adb to Wi-Fi first
   (`adb tcpip 5555`, then `adb connect <ip>:5555`).
9. **Kernel and modules come from one build:** modules must be signed by that build's key
   (`CONFIG_MODULE_SIG_FORCE`). The modules zip's `service.sh` loads nothing on another kernel.
10. **Removing a USB Wi-Fi adapter crashed Qualcomm's prima driver** before the
    `prima-netdev-notifier-own-wiphy-only.patch` fix; the release kernel has it.
11. **NetHunter app quirks:** it may save `kali-arm64` as its chroot
    (`nethunter/fix_chroot_arch.sh` fixes it); the Store can only install apps once its privileged
    extension is in `/system/priv-app` (the modules zip puts it there).
12. **Windows Defender deletes `dirtycow`**: run recowvery from Linux adb. In Git Bash, set
    `MSYS_NO_PATHCONV=1` for adb commands with device paths.
13. **Diagnosing a failed boot:** `/sys/fs/pstore/console-ramoops-0` (root) is the previous boot's
    kernel log. A kernel that dies before its pstore driver starts leaves the boot before it there.
14. **SELinux:** enforcing at boot; NetHunter switches it to permissive about 35 s after boot.
    Expected, not a fault.
15. **Build in UTC:** builds record the build machine's local time zone (`ro.build.date`, the kernel
    banner) unless `TZ=UTC`; the build scripts set it. Check any binary you publish.
16. **TWRP reboots 2 s after it runs a startup command** (for example a wipe request). It runs
    `/sbin/rebootsystem.sh` first and waits for it, which can hold it if needed.

## Checkpoints

| After | Check | Expect |
|---|---|---|
| USB debugging | `adb devices` | the tablet, `device` |
| Before the downgrade | `adb shell getprop ro.lge.swversion_arb` | `ARB01` (anything higher: stop, the downgrade could brick it) |
| Downgrade | `adb shell getprop ro.lge.swversion` | `V52120f` |
| TWRP | `adb shell getprop ro.twrp.version` (in recovery) | `3.7.0_9-0` |
| LineageOS | `adb shell getprop ro.cm.version` | `14.1-…-v521` |
| Root | `adb shell su -c id` | `uid=0(root)` |
| NetHunter | Kali Chroot Manager | `Running!` |
| Our kernel | `adb shell uname -r` | `3.10.84-nethunter` |
| Modules | `adb shell su -c cat /data/adb/modules/v521-nethunter-modules/load.log` | 14 `loaded` lines |
| USB Wi-Fi | `nethunter/wifi-selftest.sh` (adapter in the top port, no cable) | `Injection is working!` |

## When something goes wrong

- **New kernel stays on the LG logo:** recovery by keys (Yes, Yes) → in TWRP, flash the boot image
  the installer saved in `/sdcard/V521-NetHunter/` (Install → Install Image → Boot, or
  `kernel/flash_boot.sh`).
- **Android no longer boots after other changes:** restore the latest TWRP backup.
- **No recovery or worse:** download mode and LGUP **Upgrade** with the V52120f KDZ
  ([docs/recovery.md](docs/recovery.md)).

## Working style that worked

Check facts on the device instead of assuming them; test risky steps on a copy first (as with the
boot image builder, dry-run in Android and TWRP, compared byte for byte); write down each new fact
where the next person will look (the phase guides); keep fixes as `.patch` files in `patches/`;
pin every input by commit or SHA-256.
