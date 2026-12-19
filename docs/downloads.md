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
| `magisk` | `Magisk-v31.1.apk` (10,679,283 bytes) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |

The LineageOS hashes match the archive's
[SHA256SUMS](https://lineage-archive.timschumi.net/SHA256SUMS), the Ubuntu hash matches
[Ubuntu's SHA256SUMS](https://cloud-images.ubuntu.com/releases/bionic/release/SHA256SUMS), and
the Magisk hash matches the digest GitHub publishes for the
[v31.1 release](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) (all checked
2026-12-19). Magisk v31.1 needs Android 7.0 or later (minSdk 24), so it runs on LineageOS 14.1.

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
| V521 recovery image | None official; built from source by [`twrp/build-twrp.sh`](../twrp/README.md) | Untested on hardware; never committed (written to `downloads/`) |
| recowvery binaries (32-bit) | Built from pinned source by [`twrp/build-recowvery.sh`](../twrp/build-recowvery.sh) | Never committed; kept inside WSL because Windows Defender removes `dirtycow` ([why](install-twrp-recowvery.md#getting-the-binaries-to-the-tablet)) |
| LGUP 1.14 and UPPERCUT 1.0.0.0 | Community mirrors only | No official download or published hash exists; scan the files and record their hashes |
| LG USB drivers | LG's support site ("LG Mobile Driver") | Needed for LGUP and download mode |
| `addonsu-remove-14.1-arm64-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only if LineageOS's su add-on was used |
| NetHunter generic arm64, minimal rootfs | [kali.org](https://www.kali.org/get-kali/#kali-mobile) | Compare against kali.org's SHA-256 |
| platform-tools | [Google](https://developer.android.com/tools/releases/platform-tools) | `scripts/get-platform-tools.ps1`; signature checked |

Once a file is chosen and its hash confirmed, add it to the manifest so everyone gets the same
bytes.

## Stock firmware (unbrick safety net)

The Internet Archive item
[`v-52120f-00-1209`](https://archive.org/details/v-52120f-00-1209) holds
`V52120f_00_1209.kdz` (1,778,129,188 bytes), uploaded in 2026 because LG's own downloads are
gone. It is kept only as an unbrick safety net: flash it with LGUP's *Refurbish* mode from
download mode if the tablet is ever soft-bricked.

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
