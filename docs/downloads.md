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

The LineageOS hashes match the archive's
[SHA256SUMS](https://lineage-archive.timschumi.net/SHA256SUMS), and the Ubuntu hash matches
[Ubuntu's SHA256SUMS](https://cloud-images.ubuntu.com/releases/bionic/release/SHA256SUMS)
(both checked 2026-12-19).

The only V521 LineageOS builds still online are on the **unofficial**
[timschumi LineageOS archive](https://lineage-archive.timschumi.net/). The archive
throttles busy files with `SlowDownRead` (HTTP 503 plus `Retry-After`). The fetch scripts wait
and retry, and resume partial downloads.

LineageOS builds are also signed. To check the signature as well as the hash, see
[Verifying builds](https://wiki.lineageos.org/verifying-builds).

## Not pinned yet

| File | Source | Note |
|---|---|---|
| V521 recovery image | None official | See the [Phase 1 blocker](phase-1-lineageos.md#recovery-image-blocker) |
| Magisk | [GitHub releases](https://github.com/topjohnwu/Magisk/releases) | Official releases only |
| `addonsu-remove-14.1-arm64-signed.zip` | [Archive extras](https://lineage-archive.timschumi.net/extras.html) | Only if LineageOS's su add-on was used |
| NetHunter generic arm64, minimal rootfs | [kali.org](https://www.kali.org/get-kali/#kali-mobile) | Compare against kali.org's SHA-256 |
| platform-tools | [Google](https://developer.android.com/tools/releases/platform-tools) | `scripts/get-platform-tools.ps1`; signature checked |

Once a file is chosen and its hash confirmed, add it to the manifest so everyone gets the same
bytes.

## Keeping a second copy

The archive is a single point of failure. Once the ROM is downloaded and verified, mirror it
(for example to the Internet Archive) with its SHA-256, and add the mirror to the manifest.
