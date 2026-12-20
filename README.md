# LG G Pad X 8.0 (T-Mobile V521): LineageOS 14.1, TWRP and a Kali NetHunter kernel

Bring a 2016 T-Mobile LG G Pad X 8.0 back into service as a Kali NetHunter tablet: LineageOS 14.1,
the first TWRP for this tablet, root, Kali NetHunter, and a NetHunter kernel built for it.

Every phase leaves a working tablet, so the project can stop at any point and still be useful.

> [!NOTE]
> **Status (2026-12-20):** a V521 runs **LineageOS 14.1** with this repository's **TWRP 3.7.0**,
> **Magisk 25.2**, **Kali NetHunter 2026.3** and our **NetHunter kernel** (`3.10.84-nethunter`):
> HID keyboard/mouse, mac80211 injection, and USB Wi-Fi and Bluetooth drivers. A Netgear A6100 in
> the tablet's full-size USB port does monitor mode and packet injection. The bootloader refuses
> `fastboot flash`/`boot`, so TWRP goes on from inside Android: downgrade to V52120f with LGUP,
> then write it with recowvery, a tool named after the Dirty COW bug it uses
> ([guide](docs/install-twrp-recowvery.md),
> [research](docs/recovery-install-research.md)).

## Two ways to follow this

- **Quick path, no build host:** [docs/quick-path.md](docs/quick-path.md). Uses the TWRP image,
  recowvery binaries and NetHunter kernel installer this project built and tested, downloaded from
  its GitHub Release and checked by SHA-256. A Windows PC for LGUP, any Linux machine with adb for
  one step.
- **The whole method, building everything:** the phases below, in order. Every build is scripted
  from pinned sources, and every problem met on the way is written up where it happened.

Using an AI agent to do this? Point it at [AGENTS.md](AGENTS.md).

## Roadmap

| Phase | Result | Needs a Linux build host | Status |
|---|---|---|---|
| [0](docs/build-host.md) | Flashing tools and build host ready | For Phases 3 to 5 | Done |
| Stopgap | [NetHunter Rootless](docs/nethunter-rootless.md) on stock (Kali CLI + KeX, no root/HID/injection) | No | Worked; superseded by Phase 1 |
| [1](docs/phase-1-lineageos.md) | LineageOS 14.1, no carrier apps | No (TWRP and recowvery builds: yes) | **Done** ([TWRP with recowvery](docs/install-twrp-recowvery.md)) |
| [2](docs/phase-2-nethunter-lite.md) | Root, plus NetHunter Lite (Kali chroot, app, KeX, USB Wi-Fi) | No | **Working:** Magisk 25.2 + NetHunter 2026.3 (KeX, USB Wi-Fi still to test) |
| [3](docs/phase-3-build-lineageos.md) | LineageOS 14.1 built from source, restyled at build time | Yes | **Next:** route chosen (restyled 14.1, not a newer-Android port) |
| [4](docs/phase-4-nethunter-kernel.md) | Custom NetHunter kernel (HID, injection, USB Wi-Fi drivers) | Yes | **Working:** NetHunter kernel + modules boot; HID and A6100 injection tested, other adapters to try |
| [5](docs/phase-5-package-and-test.md) | NetHunter installer for the V521, flashed and tested | Yes | **Working:** TWRP zip installs kernel + modules + Store fix; KeX and other adapters to test |
| [64-bit](docs/64-bit-kernel.md) | arm64 kernel under 32-bit Android, for an arm64 Kali chroot (agent tooling) | Yes | Planned experiment |

## The tablet

| | |
|---|---|
| Codename | `v521` (T-Mobile) |
| SoC | Snapdragon 617 (MSM8952). The CPU is 64-bit, but the kernel and userspace (stock and LineageOS) are 32-bit ARM |
| RAM / storage | 2 GB / 16 GB + microSD |
| Stock / newest OS | Android 6.0.1 / LineageOS 14.1 (Android 7.1) |
| Kernel | Linux 3.10 |

Full specs, button combinations and build values: [docs/device.md](docs/device.md).

## Downloads

**Windows (PowerShell)**, from the repository folder:

```powershell
Set-ExecutionPolicy -Scope Process Bypass   # allow these unsigned scripts in this window only
.\scripts\fetch.ps1 -List            # what can be downloaded
.\scripts\fetch.ps1                  # LineageOS 14.1, SHA-256 checked
.\scripts\get-platform-tools.ps1     # adb + fastboot, no install needed
```

**Linux, WSL or Kali:**

```bash
scripts/fetch.sh --list
scripts/fetch.sh
sudo apt install adb fastboot
```

Downloads land in `downloads/`, which git ignores. A file that fails its hash check is renamed
to `.bad`; do not flash it. Then follow the [quick path](docs/quick-path.md), or the phases in
order starting with [Phase 0](docs/build-host.md).

## Repository layout

```text
AGENTS.md              notes for AI agents reproducing this for someone (CLAUDE.md imports it)
docs/                  one guide per phase, the quick path, device facts, downloads and recovery
manifest/downloads.txt pinned downloads: id, file name, SHA-256, URL
scripts/               fetch.sh / fetch.ps1 (download + verify), get-platform-tools.ps1,
                       new-build-distro.ps1 (WSL2 build environment on any drive)
tools/pii_scan.py      blocks personal data from entering the repository
.githooks/             pre-commit, commit-msg and pre-push hooks that run the scanner
twrp/                  TWRP device tree, build scripts (TWRP, 32-bit recowvery) and flash scripts
patches/               kernel, build and tool fixes, one .patch per change
kernel/                kernel build (stock or --nethunter; GNU ld, not gold), modules zip for Magisk,
                       TWRP installer zip (installer/update-binary), kernel source tarball,
                       boot image kernel swap, guarded boot writer
nethunter/             on-tablet helpers: fix_chroot_arch.sh, wifi-selftest.sh (monitor + injection)
```

## Safety

- Unlocking the bootloader **erases the tablet**.
- LG's *Factory data reset* screen (the key route to recovery) asks recovery to wipe `/data`. Only
  this project's TWRP ignores that request; with any other recovery, Yes means a wipe.
- Never flash a file that failed its hash check.
- Keep backups of stock `boot` and EFS off the tablet, and out of this repository.
- The battery dates from about 2016. If it or the back cover is swollen, stop.

Recovery paths for each risk are in [docs/recovery.md](docs/recovery.md).

## Responsible use

Kali NetHunter is a penetration-testing platform. Use it only on devices and networks you own,
or have written permission to test. You are responsible for complying with the law where you
use it.

## Contributing

Contributions are welcome, especially results from running the
[TWRP hardware checklist](twrp/README.md#hardware-checklist) on a real V521. This repository
never stores personal data or device identifiers. Hooks and CI enforce that, so read
[CONTRIBUTING.md](CONTRIBUTING.md) before your first commit.

## Credits and references

- [LineageOS wiki: v521](https://wiki.lineageos.org/devices/v521), with
  [install](https://wiki.lineageos.org/devices/v521/install/) and
  [build](https://wiki.lineageos.org/devices/v521/build/) guides
- [LineageOS device tree](https://github.com/LineageOS/android_device_lge_v521) and
  [kernel](https://github.com/LineageOS/android_kernel_lge_msm8952)
- [LineageOS build archive](https://lineage-archive.timschumi.net/) by timschumi, the last host of
  V521 builds
- Kali NetHunter: [documentation](https://www.kali.org/docs/nethunter/),
  [installing](https://www.kali.org/docs/nethunter/installing-nethunter),
  [porting with the kernel builder](https://www.kali.org/docs/nethunter/porting-nethunter-kernel-builder/),
  [patching the kernel](https://www.kali.org/docs/nethunter/nethunter-kernel-1-patching),
  [kernel list](https://stats.nethunter.com/kernels.html),
  [kernel builder](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder)
  (the 3.10 driver and injection patches used here)
- [TWRP](https://twrp.me) by TeamWin; [recowvery](https://github.com/jcadduono/android_external_dirtycow)
  by jcadduono; [AnyKernel3](https://github.com/osm0sis/AnyKernel3) by osm0sis (studied, not used:
  see Phase 5); [linux-firmware](https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git)

## License

The scripts and documentation here are [MIT licensed](LICENSE). The git history holds no binaries:
no ROMs, vendor files, firmware or device backups. The GitHub Release holds this project's own
builds (TWRP image, recowvery binaries, kernel zips) under their own licences: the kernel's GPL-2.0
source is published next to it, and each kernel zip carries `THIRD-PARTY.txt` and the licences of
the firmware and the NetHunter Store extension inside it. Everything else is downloaded from its
original source.
