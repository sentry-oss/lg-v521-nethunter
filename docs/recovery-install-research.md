# Research: getting a custom recovery onto the V521

**Status (2026-12-19): solved on a tablet.** The bootloader is unlocked, but no known V521
firmware lets fastboot write or boot an image, so TWRP was written from inside Android: downgrade
to V52120f with LGUP, then recowvery. TWRP booted and installed LineageOS 14.1, which booted. The
procedure is in [Installing TWRP with recowvery](install-twrp-recowvery.md). This page collects
what was found, with sources. Third-party firmware sites are marked as such; treat their files
and hashes as unverified until cross-checked.

## What fails on the tablet

Tested on a V521 on firmware V52120n (Android 7.0, April 2018 patch):

| Command | Result |
|---|---|
| `fastboot getvar unlocked` | `yes` |
| `fastboot getvar product` | `msm8952_b3_tmo_us` |
| `fastboot boot <image>` | upload OK, then `FAILED (remote: 'unknown command')` |
| `fastboot flash recovery <image>` | upload OK, then `FAILED (remote: 'unknown command')` |
| `fastboot reboot` | works |

Nothing is written when these fail.

## Option 1: older official firmware

**Verdict: does not help with fastboot.** No V521 firmware, Marshmallow or Nougat, is known to
have accepted `fastboot flash`:

- On Marshmallow (V52110c, 2016) users reported the flash command missing, and the author of
  the first V521 TWRP said fastboot instructions did not apply to this device
  ([XDA: root guide, p. 3](https://xdaforums.com/t/root-guide-for-lg-v521-t-mobile-version.3443747/page-3),
  [XDA: TWRP for V521/V522/V525](https://xdaforums.com/t/team-win-recovery-project-for-the-lg-g-pad-x-8-0-v521-v522-v525.3443944/)).
- On Nougat (2017) a user with an unlocked bootloader got the same `unknown command` error
  ([XDA: unofficial TWRP 3.1.1 thread](https://xdaforums.com/t/v521-recovery-twrp-twrp-3-1-1-0_v521-lineage-for-lg-g-pad-x-8-0-unofficial.3608452/)).
- The LineageOS wiki's install method for the V521 was switched to `fastboot_nexus` in June
  2017 ([lineage_wiki commit](https://github.com/LineageOS/lineage_wiki/commit/53ea4c7754)),
  but reports suggest it was never tested on real hardware.

Useful facts found along the way:

- **Firmware history (T-Mobile):** Marshmallow V52110c and V52110e (2016); Nougat V52120f
  (built Dec 2016) through V52120n (built Apr 2018, the last release). Source: the
  third-party aggregator [lg-firmwares.com](https://lg-firmwares.com/lg-v521wg-firmwares/)
  and the [XDA stock ROM thread](https://xdaforums.com/t/rom-v521-lg-stock-nougat-roms-for-lg-g-pad-x-8-0-2018-06-18.3561088/).
- **LineageOS 14.1 was most likely built against V52120f.** Its build fingerprint contains
  `16344` (day 344 of 2016, 9 Dec), which matches V52120f's build date (inference).
- **Anti-rollback:** 10c, 20f and 20l carry LG's ARB index 01, and a V52120n tablet reports
  ARB01 too (`ro.lge.swversion_arb`, checked 2026-12-19), so 20n to 20f is a same-index
  downgrade. V52120f's own `build.prop`, read from the KDZ, also says `ARB01`. Same-ARB downgrades with LGUP worked for users (for example 20h to 20f). Forcing
  firmware past a higher ARB fuse can hard-brick, so read the value on each tablet first.
- **Downgrade floor:** XDA users report that LGUP downgrades a V521 to V52120f but no further
  ([XDA: downgrade thread](https://forum.xda-developers.com/t/v521-downgrade-from-7-0-to-6-0.3558184/)).
- **The Internet Archive's V52120f KDZ is corroborated:** its MD5
  (`a0c8e88960661197b3f0583de5f62cd6`) matches the one lg-firmwares.com publishes for
  V52120f_00_1209. Other MD5s from lg-firmwares.com (unverified): 10c
  `75ac8b2578aacc26ce14a0381ca5dbb3`, 10e `0b226037f8ad7787ab2d01e513eb4192`,
  20n `348b7b81f2046c38b830186f23eda014`.
- **LGUP:** needs LG's USB drivers and a model DLL; LGUP 1.14 or 1.16 is commonly used.
  Flashes have stalled at 2 to 10% on some PCs (errors 0x2BC / 0x80000121) and were
  recovered by retrying from download mode on another PC. Windows 11 support is unverified.
  The model DLL the 2017 V521 guides link (androidfilehost) is gone as of 2026-12-19.
  UPPERCUT, a launcher for LGUP 1.14, removes the need for a model DLL on the chipsets its
  readme lists (MSM8996/8994/8992/8976/8939/8916/8226). MSM8952 is not among them, so it may
  not detect the V521. The V521's own model DLL is the fallback: the V52120f KDZ carries
  `LGUP_c.dll`, validly signed by LG (see below). A patched V20 `LGUP_common.dll` is also
  mirrored and pinned as a last resort ([LG flashing tools](downloads.md#lg-flashing-tools)).

### What the V52120f KDZ contains

Read on 2026-12-19 from the pinned `V52120f_00_1209.kdz` with
[kdztools](https://github.com/ehem/kdztools) (commit `4eaa7f7`), without touching a tablet:

- **Contents:** `V52120f_00.dz` (the firmware), `LGUP_c.dll` and `LGUP_c.dylib` (LGUP's model
  library for Windows and macOS).
- **`LGUP_c.dll`:** 2,934,440 bytes, version 1.0.28.11, valid and timestamped LG Electronics
  Inc. signature (SHA-256 `74cdac72234162aa5d2f1ca21fc5787d2aaf5d5e5d1595fc22032e9d437000e2`).
  `unkdz.py` extracts it under Python 3 without changes.
- **System image:** `undz.py` stops on this DZ because the file header's reserved padding holds
  2 non-zero bytes. With that one check turned into a warning (every chunk's MD5 and CRC32, and
  the MD5 of all chunk headers, are still verified) and run under Python 2, it rebuilds slice 52
  as a 3 GiB ext4 `system` image, read with `debugfs`:

  | Value | V52120f |
  |---|---|
  | `ro.lge.swversion` / `ro.lge.swversion_arb` | `V52120f` / `ARB01` |
  | `ro.build.version.security_patch` | `2016-12-01` |
  | `ro.product.cpu.abilist` | `armeabi-v7a,armeabi` |
  | `/system/bin/applypatch` | 152,196 bytes |
  | `/system/bin/app_process32` | 22,040 bytes (`app_process` links to it) |
  | `/system/bin/run-as` | 17,944 bytes |
  | `/system/bin/install-recovery.sh` | 838 bytes |

  These sizes match a V52120n tablet. recowvery cannot replace a file with a larger one, and
  the 32-bit `recowvery-run-as` was 18,020 bytes, so the build trims it to 16,384
  ([`sstrip_elf.py`](../twrp/sstrip_elf.py)); the trimmed binaries ran on a V52120n tablet
  (usage output only). The security patch level alone does not settle whether
  Dirty COW is fixed: Google gave that kernel fix its own level (2016-11-06), which a
  `2016-12-01` claim does not imply. The XDA reports that V52120f still has the bug remain the
  evidence until it is tried on a tablet.
- **Boot image:** `init.rc` defines `service flash_recovery /system/bin/install-recovery.sh`
  (class main, oneshot). The script checks the recovery partition against LG's stock image and,
  if it differs, rebuilds stock recovery from `boot` plus `/system/recovery-from-boot.p` with
  `applypatch`. That is the service recowvery uses, and the reason a custom recovery must be
  booted before stock Android runs again.

## Option 2: LG download mode (LAF)

**Verdict: reading partitions is uncertain; writing is unlikely on Nougat.**

- The open-source tool [lglaf](https://github.com/Lekensteyn/lglaf) can list, dump and write
  partitions through LG's download mode on older firmware.
- On newer firmware LG requires a challenge-response step before most commands
  ([protocol notes](https://github.com/Lekensteyn/lglaf/blob/master/protocol.md)), and patched
  the partition-write path ([CVE-2018-9364](https://nvd.nist.gov/vuln/detail/CVE-2018-9364)).
  No V521 reports, success or failure, were found.
- LGUP's *Partition DL* mode takes LG-format firmware files, not a raw image.

## Option 3: repack a KDZ with TWRP and flash it with LGUP

**Verdict: unlikely to work.** Studied with [`kdztools`](https://github.com/ehem/kdztools)
(unpacks and rebuilds KDZ/DZ firmware).

- A KDZ holds one DZ plus LGUP helper files; the DZ holds per-partition "chunks". Integrity
  data: each chunk carries an MD5 and a CRC32 of its data, and the DZ header carries an MD5 of
  all chunk headers. `kdztools` recomputes all of these when it rebuilds a package.
- **But the DZ header also has fields the tool's authors could never reproduce**
  (`unknown1`, and a `kdz_extras` blob on newer firmware), which they suspect is a signature or
  a keyed hash. The `kdztools` README states plainly that rebuilt KDZ files "haven't been shown
  to work," and that if the unknown field is a keyed hash, fixing it is "impossible."
- No case was found, on the V521 or any 2016-era LG MSM8952 device (G5, V20, G Pad, K-series),
  of a **modified** KDZ carrying a custom recovery being flashed with LGUP. LGUP's documented
  role on these devices is restoring **stock** firmware.

So a stock V52120f/V52120n KDZ is still worth keeping as an unbrick safety net (flash with
LGUP's *Refurbish* mode from download mode), but repacking TWRP into one is not a promising
route.

## How V521 owners actually installed TWRP in 2016 to 2018

The documented V521 routes used LGUP only to flash **stock** firmware (for example
`V52120f_00_1209.kdz`), then wrote TWRP from inside Android with
[recowvery](https://github.com/jcadduono/android_external_dirtycow), which uses the Dirty COW
kernel bug (CVE-2016-5195), and added root with SuperSU
([XDA: V521 Nougat root and TWRP guide](https://xdaforums.com/t/v521-nougat-7-0-root-twrp-guide-to-update-v521-lg-gpad-x-8-0-to-7-0-and-root.3533338/)).
XDA users report that V52120g fixed the bug, which is why the route needs V52120f. A second
2017 guide flashed a pre-rooted `.dz` with a patched LGUP DLL; both of its downloads are dead
links as of 2026-12-19. The sibling T-Mobile V10/V20 route wrote TWRP to the `laf` partition
through a bug in LG's download mode (lglaf / "LafSploit"), then flashed recovery from inside
TWRP. None of the documented paths used a repacked KDZ.

## Where this leaves us

The workable route, all owner-side and with public tools:

1. **Downgrade** V52120n to V52120f with LGUP's **UPGRADE** process, through UPPERCUT. Both are
   ARB01, so the downgrade does not cross an anti-rollback index.
2. **Write TWRP with recowvery** on V52120f. Everything on the V521 is 32-bit, so this
   repository builds both recowvery ([`twrp/build-recowvery.sh`](../twrp/build-recowvery.sh)) and
   TWRP ([`twrp/build-twrp.sh`](../twrp/build-twrp.sh)) for 32-bit ARM; the 64-bit builds other
   guides ship do not run on it.
3. **Install LineageOS 14.1** from TWRP ([Phase 1](phase-1-lineageos.md)).

Step by step, with the scripts that did it:
[Installing TWRP with recowvery](install-twrp-recowvery.md).

## Answered on a tablet (2026-12-19)

- **UPPERCUT 1.0.0.0 detects the V521** (LGUP showed `LG-V521`), although its readme does not
  list MSM8952. The KDZ's `LGUP_c.dll` was not needed.
- **LGUP refuses REFURBISH for this KDZ** (`0x2000 … does NOT support "REFURBISH" process`, before
  anything is written). **UPGRADE works**, keeps user data, and keeps the bootloader unlocked.
- **V52120f's kernel still has Dirty COW:** the in-memory `applypatch` matched the replacement byte
  for byte, and recowvery completed. Its `2016-12-01` patch level did not settle this; the tablet
  did.
- **Every V521 kernel is 32-bit**, including the published LineageOS 14.1 kernel. A TWRP built
  for arm64 panics with `No init found`; a 32-bit TWRP with LG's kernel works.

## Open questions

- Is the DZ `unknown1` field a plain hash (repack might be fixable) or a keyed one (not fixable)?
- Does V52120n download mode enforce per-partition signatures beyond the header hashes?
- The LineageOS wiki lists install method `fastboot_nexus` for the V521, which assumes
  `fastboot flash` works. On V52120n it does not (tested). Which build/firmware did the wiki
  assume? The maintainer may simply never have tested it.
