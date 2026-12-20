# Phase 5: package, flash and test

**Result:** a NetHunter installer zip for the V521 that carries the Phase 4 kernel, flashed and
checked feature by feature.
**Needs:** the kernel image from Phase 4, LineageOS and Magisk on the tablet, and a TWRP
backup of `boot`.
**Status:** draft, not yet tested.

## Build the installer

Kali's [installer](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer)
reads device definitions and kernel images from the
[kernels repository](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels),
which `bootstrap.sh` clones into `kernels/`.

1. **Get the installer:**

   ```bash
   git clone https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer
   cd kali-nethunter-installer
   ./bootstrap.sh
   ```

2. **Add the V521 to `kernels/devices.yml`:**

   ```yaml
   - v521:
       model  : LG G Pad X 8.0 (T-Mobile)
       kernels:
         - id          : v521-los
           description : LG G Pad X 8.0 (T-Mobile) for LineageOS 14.1
           kernelstring: NetHunter kernel for LG G Pad X 8.0
           arch        : armhf   # 32-bit, like LineageOS 14.1 on the V521
           boot_partition: /dev/block/bootdevice/by-name/boot
           devicenames : v521
           versions    :
             - android    : nougat
               linux      : "3.10"
               description: LineageOS 14.1 (Android 7.1)
               source     : 'git clone <your kernel fork> -b <branch>'
   ```

3. **Drop in the kernel:** copy `Image.gz-dtb` (and any modules) to `kernels/nougat/v521-los/`.
4. **Build:**

   ```bash
   ./build.py --kernel v521-los --nougat --rootfs minimal
   ```

5. **Flash it.** In TWRP, back up `boot`, then flash the new zip on top of LineageOS and Magisk.

## Test

| Test | How | Pass |
|---|---|---|
| Kali chroot | NetHunter app → Kali Chroot Manager | Chroot starts |
| HID keyboard | USB to a PC → HID Attacks → test string | Text types on the PC |
| USB Wi-Fi | OTG adapter → `iw dev`, `airmon-ng start wlan1` | Monitor mode comes up |
| Injection | `aireplay-ng --test wlan1mon` | "Injection is working" |
| KeX | NetHunter KeX → start server | Desktop connects |

Run the HID and injection tests only against your own computer and network.

## When everything passes

- Mirror the ROM, the kernel source branch and the installer zip somewhere durable, with
  their SHA-256 sums, and list them in [`manifest/downloads.txt`](../manifest/downloads.txt).
- Consider a merge request to `kali-nethunter-kernels` so the V521 gets an official entry.
