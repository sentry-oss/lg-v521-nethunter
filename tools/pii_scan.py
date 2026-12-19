#!/usr/bin/env python3
"""pii_scan.py - keep personal data out of this repository.

Runs from the git hooks in .githooks/ and in CI. It looks for:

  * e-mail addresses (other than no-reply and example.* addresses)
  * IMEIs, MAC addresses and private/LAN IPv4 addresses
  * Android serial, IMEI and MAC properties (getprop output, adb device lists)
  * user-profile paths such as C:\\Users\\<name>, /home/<name>, /Users/<name>
  * Wi-Fi credentials, API tokens and private keys
  * files that never belong here (ROMs, backups, captures, logs, keys, anything
    over 5 MB) and images that still carry EXIF/XMP metadata
  * commit author/committer addresses that are not no-reply addresses
  * a private deny-list of literal strings (names, handles, hostnames), read from
    .git/info/pii-denylist locally or the PII_DENYLIST environment variable in CI.
    Entries match whole words; start one with "*" to match it inside longer words too.
    The deny-list never lives in the repository and its matches are never printed.

Usage:
  pii_scan.py --staged           staged changes and commit identity (pre-commit hook)
  pii_scan.py --message FILE     a commit message (commit-msg hook)
  pii_scan.py --all              every tracked file in the working tree
  pii_scan.py --history [REV]    every commit, message and file version reachable from REV
  pii_scan.py PATH [PATH ...]    any files, e.g. a log you are about to share

To accept a false positive, put "pii-scan: allow" on the same line.
Exit status: 0 clean, 1 findings, 2 usage or git error.
"""

import argparse
import fnmatch
import os
import re
import subprocess
import sys

ALLOW_MARKER = "pii-scan: allow"
MAX_FILE_BYTES = 5 * 1024 * 1024

ALLOWED_EMAIL = re.compile(
    r"(?i)^(?:[^@\s]+@users\.noreply\.github\.com"
    r"|noreply@github\.com"
    r"|noreply@anthropic\.com"
    r"|git@(?:github|gitlab)\.com"
    r"|[^@\s]+@example\.(?:com|org|net))$"
)

PLACEHOLDER_MACS = {
    "00:00:00:00:00:00", "ff:ff:ff:ff:ff:ff", "02:00:00:00:00:00",
    "00:11:22:33:44:55", "01:23:45:67:89:ab", "aa:bb:cc:dd:ee:ff",
}

# Matched against the lower-cased file name; any path component in BLOCKED_DIRS also blocks.
BLOCKED_NAMES = [
    "*.zip", "*.img", "*.kdz", "*.dz", "*.tot", "*.apk", "*.tar", "*.tar.*", "*.tgz",
    "*.7z", "*.xz", "*.lz4", "*.win", "*.win[0-9][0-9][0-9]", "*.win.sha2",
    "*.pcap", "*.pcapng", "*.cap", "*.hccapx", "*.22000",
    "*.log", "logcat*", "dmesg*", "getprop*", "bugreport*", "last_kmsg*", "tombstone*",
    "wpa_supplicant*.conf", "*.ovpn", ".env", ".env.*",
    "*.pem", "*.key", "*.p12", "*.pfx", "*.keystore", "*.jks", "*.kdbx",
    "id_rsa*", "id_ecdsa*", "id_ed25519*",
]
BLOCKED_DIRS = {"downloads", "backups"}  # TWRP keeps backups in TWRP/BACKUPS/<serial>/
IMAGE_EXTS = (".jpg", ".jpeg", ".png", ".webp", ".heic", ".heif", ".tif", ".tiff", ".gif")
IMAGE_METADATA_MARKERS = (b"Exif\x00\x00", b"eXIf", b"<x:xmpmeta", b"http://ns.adobe.com/xap/1.0/")


def _luhn_ok(digits):
    total = 0
    for i, ch in enumerate(reversed(digits)):
        d = int(ch)
        if i % 2:
            d = d * 2 - 9 if d > 4 else d * 2
        total += d
    return total % 10 == 0


def _email_ok(m):
    value = m.group(0)
    if ALLOWED_EMAIL.match(value):
        return False
    return not re.search(r"@\d+x\.(?:png|jpe?g|svg|webp)$", value, re.I)  # icon@2x.png


RULES = [
    ("email", re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}"), _email_ok),
    ("imei", re.compile(r"(?<![\w.])\d{15}(?![\w.])"), lambda m: _luhn_ok(m.group(0))),
    ("mac-address",
     re.compile(r"(?<![0-9A-Fa-f][:-])\b[0-9A-Fa-f]{2}([:-])(?:[0-9A-Fa-f]{2}\1){4}[0-9A-Fa-f]{2}\b(?![:-][0-9A-Fa-f])"),
     lambda m: m.group(0).lower().replace("-", ":") not in PLACEHOLDER_MACS),
    ("private-ip",
     re.compile(r"(?<![\d.])(?:10(?:\.\d{1,3}){3}|192\.168(?:\.\d{1,3}){2}|172\.(?:1[6-9]|2\d|3[01])(?:\.\d{1,3}){2}"
                r"|100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7])(?:\.\d{1,3}){2}|169\.254(?:\.\d{1,3}){2})(?!\d|\.\d)"),
     None),
    ("user-path",
     re.compile(r"(?i)\b[a-z]:[\\/]{1,2}users[\\/]{1,2}(?!(?:public|default|all users|you|username|user|name)\b)"
                r"[^\\/\s\"'<>:*?|%$]+"),
     None),
    ("user-path",
     re.compile(r"(?i)(?<![\w.])/(?:mnt/)?[a-z]/users/(?!(?:public|default|you|username|user|name)\b)[^/\s\"'<>%$]+"),
     None),
    ("user-path",
     re.compile(r"(?<![\w.~])/home/(?!(?:user|kali|ubuntu|runner|builder|pi|you|username)\b)[a-z_][a-z0-9_-]*"),
     None),
    ("user-path", re.compile(r"(?<![\w.:])/Users/(?!(?:Shared|you|username|user|name)\b)[A-Za-z0-9_.-]+"), None),
    ("device-id",
     re.compile(r"(?i)\[(?:ro\.(?:boot\.)?serialno|ro\.boot\.(?:wifi|bt)?macaddr|persist\.radio\.imei\d?|ril\.serialnumber"
                r"|gsm\.(?:baseband\.)?imei|ro\.ril\.oem\.(?:imei|meid|sno)|ro\.boot\.imei)\]\s*:\s*\[[^\]\s<]+\]"),
     None),
    ("device-id",
     re.compile(r"(?i)\b(?:serialno|serial[_ -]?number|imei|meid|iccid|imsi)\b\s*[:=]\s*[\"']?(?![<$%{])[A-Za-z0-9]{6,}"),
     None),
    ("device-id",
     re.compile(r"^\s*(?!0123456789ABCDEF\b|emulator-\d+\b)(?=[A-Za-z]*\d)[A-Za-z0-9]{8,24}\s+"
                r"(?:device|unauthorized|recovery|sideload|fastboot|bootloader|offline|rescue)\s*$"),
     None),
    ("wifi-credential", re.compile(r"(?i)\b(?:psk|wpa_passphrase|ssid)\s*=\s*\"?(?![<$%{\"])[^\s\"]+"), None),
    ("secret",
     re.compile(r"(?i)\b(?:api[_-]?key|secret|token|passw(?:or)?d|passphrase)\b\s*[:=]\s*[\"']?(?![<$%{])[^\s\"']{8,}"),
     None),
    ("secret", re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,})"), None),
    ("secret", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"), None),
    ("secret", re.compile(r"\b(?:AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|xox[abprs]-[A-Za-z0-9-]{10,}|sk-ant-[A-Za-z0-9_-]{20,})"), None),
]


class GitError(Exception):
    pass


def git_bytes(*args, stdin=None):
    proc = subprocess.run(["git", *args], input=stdin, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if proc.returncode != 0:
        raise GitError(f"git {' '.join(args)}: {proc.stderr.decode('utf-8', 'replace').strip()}")
    return proc.stdout


def git(*args):
    return git_bytes(*args).decode("utf-8", "replace")


def redact(value):
    value = value.strip()
    return value[:2] + "..." + value[-2:] if len(value) > 8 else "<redacted>"


class Scanner:
    def __init__(self, denylist):
        self.denylist = denylist
        self.findings = {}
        self.checked = 0

    def add(self, where, line, kind, detail):
        self.findings.setdefault((where, line, kind), detail)

    def deny_hits(self, text):
        low = text.lower()
        return [i for i, (anywhere, entry, word) in enumerate(self.denylist, 1)
                if (entry in low if anywhere else word.search(low))]

    def text(self, where, text):
        for lineno, line in enumerate(text.splitlines(), 1):
            if ALLOW_MARKER in line:
                continue
            for idx in self.deny_hits(line):
                self.add(where, lineno, "deny-list", f"entry #{idx}")
            for kind, pattern, check in RULES:
                for m in pattern.finditer(line):
                    if check is None or check(m):
                        self.add(where, lineno, kind, redact(m.group(0)))

    def file(self, path, data, where=None, size=None):
        where = where or path
        self.checked += 1
        norm = path.replace("\\", "/")
        self.text(f"{where} (file name)", norm)
        parts = [p.lower() for p in norm.split("/")]
        if any(p in BLOCKED_DIRS for p in parts[:-1]) or any(fnmatch.fnmatch(parts[-1], pat) for pat in BLOCKED_NAMES):
            self.add(where, 0, "blocked-file", "this kind of file must never be committed")
        size = len(data) if size is None else size
        if size > MAX_FILE_BYTES:
            self.add(where, 0, "too-large", f"{size // 1024} KiB; limit is {MAX_FILE_BYTES // 1024} KiB")
            return
        if parts[-1].endswith(IMAGE_EXTS) and any(m in data for m in IMAGE_METADATA_MARKERS):
            self.add(where, 0, "image-metadata", "strip EXIF/XMP first, e.g. exiftool -all= FILE")
        if b"\0" in data[:8192]:
            return  # binary: name, size and metadata checks only
        self.text(where, data.decode("utf-8", "replace"))

    def identity(self, where, name, email):
        if not ALLOWED_EMAIL.match(email):
            self.add(where, 0, "identity-email", f"{redact(email)} is not a no-reply address")
        for idx in self.deny_hits(f"{name} {email}"):
            self.add(where, 0, "deny-list", f"entry #{idx}")


def load_denylist():
    raw = os.environ.get("PII_DENYLIST", "").splitlines()
    try:
        path = git("rev-parse", "--git-path", "info/pii-denylist").strip()
        with open(path, encoding="utf-8") as fh:
            raw += fh.read().splitlines()
    except (GitError, OSError):
        pass
    # Entries match as whole words ("acme" hits "ACME-PC" but not "acmeconfig");
    # a leading "*" matches anywhere, even inside longer words.
    entries, seen = [], set()
    for line in raw:
        line = line.strip().lower()
        if line.startswith("#") or line in seen:
            continue
        anywhere = line.startswith("*")
        text = line.lstrip("*").strip()
        if len(text) >= 3:
            seen.add(line)
            entries.append((anywhere, text, re.compile(r"(?<![a-z0-9])" + re.escape(text) + r"(?![a-z0-9])")))
    return entries


def scan_staged(sc):
    names = git_bytes("diff", "--cached", "--name-only", "-z", "--diff-filter=ACMRT").decode("utf-8", "replace")
    for path in filter(None, names.split("\0")):
        sc.file(path, git_bytes("show", f":{path}"))
    for var in ("GIT_AUTHOR_IDENT", "GIT_COMMITTER_IDENT"):
        m = re.match(r"^(.*?) <([^>]*)>", git("var", var))
        if m:
            sc.identity(f"commit identity ({var})", m.group(1), m.group(2))


def scan_message(sc, path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        lines = []
        for line in fh:
            if line.startswith("# ------------------------ >8"):
                break
            if not line.startswith("#"):
                lines.append(line)
    sc.text("commit message", "".join(lines))


def scan_all(sc):
    for path in filter(None, git_bytes("ls-files", "-z").decode("utf-8", "replace").split("\0")):
        if os.path.isfile(path):
            with open(path, "rb") as fh:
                sc.file(path, fh.read())


def scan_history(sc, rev):
    log = git_bytes("log", "--format=%H%x1f%an%x1f%ae%x1f%cn%x1f%ce%x1f%B%x1e", rev).decode("utf-8", "replace")
    for record in log.split("\x1e"):
        record = record.strip("\n")
        if not record:
            continue
        sha, an, ae, cn, ce, body = record.split("\x1f", 5)
        where = f"commit {sha[:10]}"
        sc.identity(f"{where} author", an, ae)
        sc.identity(f"{where} committer", cn, ce)
        sc.text(f"{where} message", body)
    paths = {}
    for line in git("rev-list", "--objects", rev).splitlines():
        sha, _, path = line.partition(" ")
        if path:
            paths.setdefault(sha, path)
    if not paths:
        return
    batch = git_bytes("cat-file", "--batch-check=%(objectname) %(objecttype) %(objectsize)",
                      stdin="\n".join(paths).encode()).decode().splitlines()
    for entry in batch:
        sha, kind, size = entry.split()
        if kind != "blob":
            continue
        where = f"{paths[sha]} @ blob {sha[:10]}"
        size = int(size)
        data = b"" if size > MAX_FILE_BYTES else git_bytes("cat-file", "blob", sha)
        sc.file(paths[sha], data, where=where, size=size)


def main(argv=None):
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    ap = argparse.ArgumentParser(description="Keep personal data out of this repository.")
    ap.add_argument("--staged", action="store_true", help="scan staged changes and the commit identity")
    ap.add_argument("--message", metavar="FILE", help="scan a commit message file")
    ap.add_argument("--all", action="store_true", help="scan every tracked file in the working tree")
    ap.add_argument("--history", nargs="?", const="HEAD", metavar="REV",
                    help="scan every commit, message and file version reachable from REV (default HEAD)")
    ap.add_argument("paths", nargs="*", help="extra files to scan")
    args = ap.parse_args(argv)
    if not (args.staged or args.message or args.all or args.history or args.paths):
        ap.error("nothing to scan: give --staged, --message, --all, --history or a path")

    try:
        top = git("rev-parse", "--show-toplevel").strip()
    except GitError:
        top = None
    if top and (args.staged or args.all or args.history):
        os.chdir(top)

    sc = Scanner(load_denylist())
    try:
        if args.staged:
            scan_staged(sc)
        if args.message:
            scan_message(sc, args.message)
        if args.all:
            scan_all(sc)
        if args.history:
            scan_history(sc, args.history)
    except GitError as exc:
        print(f"pii-scan: {exc}", file=sys.stderr)
        return 2
    for path in args.paths:
        with open(path, "rb") as fh:
            sc.file(path, fh.read())

    if not sc.findings:
        print(f"pii-scan: clean ({sc.checked} file(s) checked, {len(sc.denylist)} deny-list entries)", file=sys.stderr)
        return 0
    print(f"pii-scan: {len(sc.findings)} finding(s) - nothing was committed or pushed", file=sys.stderr)
    for (where, line, kind), detail in sorted(sc.findings.items()):
        loc = f"{where}:{line}" if line else where
        print(f"  {loc}  [{kind}]  {detail}", file=sys.stderr)
    print("Fix: remove it or use a placeholder (see CONTRIBUTING.md). A false positive can be marked\n"
          f"with \"{ALLOW_MARKER}\" on the same line. Commit identity: use a GitHub no-reply address.",
          file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
