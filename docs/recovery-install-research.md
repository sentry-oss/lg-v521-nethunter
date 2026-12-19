# Research: getting a custom recovery onto the V521

**Status (2026-12-19):** open problem. The bootloader is unlocked, but no known V521
firmware lets fastboot write or boot an image, so the usual way to install TWRP does not
work. This page collects what was found so far, with sources. Third-party firmware sites
are marked as such; treat their files and hashes as unverified until cross-checked.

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
- **Anti-rollback:** 10c, 20f and 20l carry LG's ARB index 01; 20n's value is unknown.
  Same-ARB downgrades with LGUP worked for users (for example 20h to 20f). Forcing firmware
  past a higher ARB fuse can hard-brick. Read 20n's ARB value before any downgrade.
- **The Internet Archive's V52120f KDZ is corroborated:** its MD5
  (`a0c8e88960661197b3f0583de5f62cd6`) matches the one lg-firmwares.com publishes for
  V52120f_00_1209. Other MD5s from lg-firmwares.com (unverified): 10c
  `75ac8b2578aacc26ce14a0381ca5dbb3`, 10e `0b226037f8ad7787ab2d01e513eb4192`,
  20n `348b7b81f2046c38b830186f23eda014`.
- **LGUP:** needs LG's USB drivers and a model DLL; LGUP 1.14 or 1.16 is commonly used.
  Flashes have stalled at 2 to 10% on some PCs (errors 0x2BC / 0x80000121) and were
  recovered by retrying from download mode on another PC. Windows 11 support is unverified.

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

Correction to an earlier draft of this page: the documented V521 routes used LGUP only to flash
**stock** firmware (for example `V52120f_00_1209.kdz`), and then installed TWRP and root with a
**software exploit**, which is outside this project's scope. The sibling T-Mobile V10/V20 route
wrote TWRP to the `laf` partition using an exploit in LG's download mode (lglaf / "LafSploit"),
then flashed recovery from inside TWRP. Every documented path to a custom recovery on this
device family went through an exploit; none used a repacked KDZ.

## Where this leaves us

No **non-exploit, owner-side** method to write a custom recovery to this tablet, on its current
firmware, has turned up. The fastboot route is blocked on the device, the KDZ-repack route is
blocked by an unsolved verification field, and the download-mode route needs an exploit. The
honest options are: keep the exploit-based paths out of scope and run the tablet with
[NetHunter Rootless](nethunter-rootless.md) on stock, or treat a custom recovery as a research
problem still to be solved.

## Open questions

- Is the DZ `unknown1` field a plain hash (repack might be fixable) or a keyed one (not fixable)?
- Does V52120n download mode enforce per-partition signatures beyond the header hashes?
- The LineageOS wiki lists install method `fastboot_nexus` for the V521, which assumes
  `fastboot flash` works. On V52120n it does not (tested). Which build/firmware did the wiki
  assume? The maintainer may simply never have tested it.
