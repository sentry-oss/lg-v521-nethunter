# Contributing

Thanks for helping. Most of this project is careful notes, so short, verified steps beat long
guesses: mark anything you have not tested yourself as *(unverified)*.

## The one hard rule: no personal data

Nothing that identifies a person, a device or a network goes into this repository, including
its commit history. Removing something after it is pushed does not un-leak it.

**Never commit:**

- names, usernames, e-mail addresses, hostnames, home paths (`C:\Users\<you>`, `/home/<you>`)
- device serial numbers, IMEI or MEID, MAC addresses, SIM details
- IP addresses on your network, SSIDs, Wi-Fi passwords, API tokens, keys
- raw logs (`logcat`, `dmesg`, `getprop`, bugreports); they are full of the above
- TWRP backups (EFS holds the IMEI), ROMs, firmware, vendor blobs, packet captures
- photos or screenshots with EXIF/XMP metadata

**Use placeholders instead:**

| Instead of | Write |
|---|---|
| your device's serial | `<serial>` |
| an IMEI / MAC address | `<imei>` / `02:00:00:00:00:00` |
| a LAN address | `192.0.2.10` (reserved for documentation) |
| a Windows or Linux home path | `%UserProfile%\...` or `~/...` |
| an e-mail address | `you@example.com` |

## One-time setup

```sh
git config core.hooksPath .githooks
git config user.email "<id>+<username>@users.noreply.github.com"
```

Find your no-reply address under GitHub → Settings → Emails. The hooks need Python 3.8 or newer.

Then list your own identifiers in `.git/info/pii-denylist`, one per line: your real name,
handles, e-mail domains, your PC's hostname, your SSID, your tablet's serial. Entries match
whole words; start one with `*` to match it inside longer words too. Git never commits or
pushes anything inside `.git/`, and the scanner never prints a deny-list match, so the list
stays private.

## What the hooks check

| Hook | Checks |
|---|---|
| `pre-commit` | Staged files (content, names, sizes, image metadata) and your commit identity |
| `commit-msg` | The commit message |
| `pre-push` | Every commit, message and file version being pushed, including old ones |

CI runs the same scan over the full history on every push and pull request. Maintainers can add
their own deny-list as the repository secret `PII_DENYLIST` (one entry per line).

A false positive can be marked by putting `pii-scan: allow` on the same line. Use it sparingly;
reviewers will ask why.

## Scan before you share

About to paste a log into an issue? Check it first:

```sh
python tools/pii_scan.py path/to/logcat.txt
```

## If something slips through

- **Not pushed yet:** `git reset --soft HEAD~1`, fix the files, commit again.
- **Already pushed:** treat it as leaked. Rotate anything secret, rewrite history with
  [`git filter-repo`](https://github.com/newren/git-filter-repo), force-push, and ask GitHub
  Support to purge cached views.

## Style

- Docs: one guide per phase in `docs/`, short steps, a checkpoint list at the end.
- Scripts: provide both `bash` and Windows PowerShell 5.1 versions where it makes sense, and
  keep `.ps1` files ASCII-only (PowerShell 5.1 misreads UTF-8 without a BOM).
- Pin every download in `manifest/downloads.txt` with its SHA-256, taken from the publisher.
