# Downloads and checksums

Every pinned file is listed in [`manifest/downloads.txt`](../manifest/downloads.txt), and the
fetch scripts refuse a file whose SHA-256 does not match. Everything lands in `downloads/`,
which git ignores.

```powershell
.\scripts\fetch.ps1 -List      # Windows
.\scripts\fetch.ps1            # default: LineageOS 14.1 20181124
```

```bash
scripts/fetch.sh --list        # Linux / WSL / Kali
scripts/fetch.sh
```

## Pinned files

| Id | File | SHA-256 |
|---|---|---|
| `lineage` | `lineage-14.1-20181124-nightly-v521-signed.zip` (343,259,816 bytes) | `2cab08863f695aaedb221524ab7bd6763c08d495cd81f4c7893bb369b47e422f` |
| `lineage-fallback` | `lineage-14.1-20180224-nightly-v521-signed.zip` | `d4c231cd62b31ed098181c2b5188151eed7525f54b1a8ee942a48c3957ef4596` |
| `ubuntu-18.04-wsl` | `ubuntu-18.04-server-cloudimg-amd64-wsl.rootfs.tar.gz` | `b04539d2412a711dd69738a736aa17626869b3cb23e21538961a96667c0b31a6` |
| `magisk-v25.2` | `Magisk-v25.2.apk` (11,278,270 bytes) | `0bdc32918b6ea502dca769b1c7089200da51ea1def170824c2812925b426d509` |
| `magisk` | `Magisk-v31.1.apk` (10,679,283 bytes) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| `nethunter-armhf` | `kali-nethunter-2026.3-generic-armhf-minimal.zip` (318,100,057 bytes) | `3afe04988e08c94605cf1cf08209388fa74c033473dc9250b0992f99dcb8ae98` |

The LineageOS hashes match the archive's
[SHA256SUMS](https://lineage-archive.timschumi.net/SHA256SUMS), the Ubuntu hash matches
[Ubuntu's SHA256SUMS](https://cloud-images.ubuntu.com/releases/bionic/release/SHA256SUMS), and
the Magisk hash matches the digest GitHub publishes for the
[v31.1 release](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) (all checked
2026-12-19). **Use Magisk v25.2 on the V521:** v31.1's `magiskboot` cannot unpack the LineageOS
boot image (`invalid gzip header` on its 32-bit zImage) and stops before writing anything, while
v25.2's unpacks it cleanly and rooted a V521. GitHub publishes no digest for the 2022 v25.2 file,
so it is pinned after checking that it is signed with the same certificate as v31.1 (`CN=John Wu`,
SHA-256 `B4:CB:83:B4:…:3E:E6`).

The NetHunter image is Kali's 32-bit (armhf) generic build. Kali publishes no signature for its
NetHunter folders, so its hash was checked against three Kali sources: `SHA256SUMS` on
kali.download, `SHA256SUMS` on artifacts.kali.org (where the manifest's second URL points), and the
hash on kali.org's [download page](https://www.kali.org/get-kali/#kali-mobile).

### This project's builds (GitHub Release `v521-2026.12.20`)

Built by this repository's scripts from pinned sources, for the [quick path](quick-path.md). The
git history itself holds no binaries.

| Id | File | SHA-256 |
|---|---|---|
| `twrp-v521` | `twrp-3.7.0_9-v521-20261220.img` (17,766,400 bytes; ignores LG's wipe request) | `79c674c2935b48073a54dddf3433f28b23d343998c83e131c02bf7482223d9c9` |
| `recowvery-v521` | `recowvery-v521-armv7.zip` (33,940 bytes) | `dec51604e1ff22f9d1cd8354f46860a39591d946d32bd554c690ba689b4c5409` |
| `nethunter-kernel` | `v521-nethunter-installer-3.10.84-nethunter.zip` (19,491,223 bytes) | `489ff2e4d6b820e07d49f8459973617176bb0cce9f1817fa640edf948dd46d42` |
| `nethunter-modules` | `v521-nethunter-modules-3.10.84-nethunter.zip` (9,827,964 bytes) | `bbf0d78b9050db230dd5a3d844c17d32985745a3cb3831b8720328a7df038933` |
| `kernel-source` | `linux-3.10.84-nethunter-source.tar.xz` (89,176,932 bytes; GPL source of the kernel and modules) | `d504db69c7ce923d965274845da26e002d6ad46c198f86e97a7387263964677b` |

### LG flashing tools

Needed only for the V52120f downgrade in
[Installing TWRP with recowvery](install-twrp-recowvery.md). LG never published LGUP, and
UPPERCUT's original host (Codefire) is gone, so there is no official source or official hash.
These ids are pinned to the copies on [RootJunkysDL](https://rootjunkysdl.com/), after the checks
below (2026-12-19):

| Id | File | SHA-256 | How it was checked |
|---|---|---|---|
| `lgup` | `LGUP_Store_Frame_Ver_1_14_3.msi` (15,288,320 bytes) | `1a8f1bf03cf6c43d587d8c580ba21cdfc9cf20151cbc413383471e2b91647e45` | MD5 `fac29856b69e1c7275cb80257af319bb` matches the one [HighOnAndroid](https://download.highonandroid.com/file/Tools/LG/LGUP/1.14.3/LGUP_Store_Frame_Ver_1_14_3.msi.html) publishes for its copy. The MSI is unsigned, but `LGUP.exe` 1.14.0.3 inside it has a valid LG Electronics signature. |
| `lg-driver` | `LGMobileDriver_WHQL_Ver_4.8.0.exe` | `2b0b3dadbd35fe4cbd15b262196b082e561c8587d40d97e0fae3789d1777afe8` | Valid, timestamped LG Electronics Inc. code signature. |
| `uppercut` | `UPPERCUT_1.0.0.0.zip` | `6fdbda289d4d8b45ec551afa446791fa3c13047ec0c36c6c0d0f25e9cf52f219` | Unsigned, and no independent hash exists. Its version info (CODEFIRE, UPPERCUT 1.0.0.0, 2016) and readme match autoprime's release. **Its readme lists MSM8996/8994/8992/8976/8939/8916/8226, not the V521's MSM8952.** |
| `lgup-dll-patched` | `LGUP_V20dll_Patched.zip` | `ac7d934ed3c00cbed19256f9cea28bfa969c447d3b36b773fb115a0975ce25da` | Patched copies of LG-signed `LGUP.exe` and `LGUP_common.dll`; their signatures no longer match, as expected for patched files, so what the patch changed cannot be checked. Last resort: the `LGUP_c.dll` inside the V52120f KDZ (validly LG-signed, see [recovery research](recovery-install-research.md#what-the-v52120f-kdz-contains)) is the preferred fallback. |

Windows Defender reported no threats in any of them.

### Where the LineageOS builds come from

The V521 builds survive in two places, and neither is official:

- the [timschumi LineageOS archive](https://lineage-archive.timschumi.net/), which holds both
  builds. It is a single donation-funded server; on 2026-12-19 its storage answered every
  download with `SlowDownRead` (HTTP 503).
- the [Internet Archive](https://archive.org/details/lineage-14.1-20181124-nightly-v521-signed),
  which holds the 20181124 build. Its SHA-1 matches the archive's
  [SHA1SUMS](https://lineage-archive.timschumi.net/SHA1SUMS).

The manifest lists the Internet Archive first, which spares the volunteer archive's bandwidth.
The fetch scripts try each source in order, retry briefly, resume partial downloads, and accept
a copy only if its SHA-256 matches.

LineageOS builds are also signed. To check the signature as well as the hash, see
[Verifying builds](https://wiki.lineageos.org/verifying-builds).

## Not pinned yet

| File | Source | Note |
|---|---|---|
| V521 recovery image, your own build | [`twrp/build-twrp.sh`](../twrp/README.md) | The release copy is pinned above (`twrp-v521`). The first tested image (before the no-wipe flag), `twrp-3.7.0_9`, had SHA-256 `62ddec0430b20465ff51bd29dc8d4aca420da7655248eb79b6b922308afab585`, and the script reproduced it byte for byte |
| recowvery binaries (32-bit), your own build | [`twrp/build-recowvery.sh`](../twrp/build-recowvery.sh) | The release copy is pinned above (`recowvery-v521`). Keep them off Windows drives: Windows Defender removes `dirtycow` ([why](install-twrp-recowvery.md#getting-the-binaries-to-the-tablet)) |
| `addonsu-remove-14.1-arm-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only if LineageOS's su add-on was used |
| platform-tools | [Google](https://developer.android.com/tools/releases/platform-tools) | `scripts/get-platform-tools.ps1`; signature checked |

Once a file is chosen and its hash confirmed, add it to the manifest so everyone gets the same
bytes.

## Stock firmware (unbrick safety net)

The Internet Archive item
[`v-52120f-00-1209`](https://archive.org/details/v-52120f-00-1209) holds
`V52120f_00_1209.kdz` (1,778,129,188 bytes), uploaded in 2026 because LG's own downloads are
gone. It is the firmware the TWRP install downgrades to, and an unbrick safety net: flash it with
LGUP's **Upgrade** mode from download mode (LGUP refuses *Refurbish* for this KDZ with error
`0x2000`). It is also where the TWRP build takes LG's kernel from.

LG publishes no official hash, but its MD5 (`a0c8e88960661197b3f0583de5f62cd6`) matches on two
independent sources (archive.org and lg-firmwares.com), so the manifest pins it by the SHA-256
of that copy (`64c4ab03…`). Fetch it on demand; it is never committed (`*.kdz` is git-ignored):

```powershell
.\scripts\fetch.ps1 firmware-stock
```

See [recovery.md](recovery.md) and the [recovery-install research](recovery-install-research.md).

## Keeping a second copy

Both LineageOS sources could disappear. The 20180224 fallback build exists only on the
volunteer archive. Once it is downloaded and verified, consider mirroring it to the Internet
Archive and adding that URL to the manifest.
