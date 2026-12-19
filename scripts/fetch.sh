#!/usr/bin/env bash
# Download files listed in manifest/downloads.txt into downloads/ and verify their SHA-256.
#
#   scripts/fetch.sh                      # the default LineageOS build
#   scripts/fetch.sh lineage-fallback     # any id(s) from the manifest
#   scripts/fetch.sh --list               # show what can be downloaded
#
# Mirrors are tried in manifest order, and interrupted downloads resume on the next run.
# A file whose hash does not match is renamed to <file>.bad and must not be flashed.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
manifest="$root/manifest/downloads.txt"
dest="$root/downloads"

entries() { grep -vE '^[[:space:]]*(#|$)' "$manifest"; }

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

case "${1:-}" in
  -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  -l|--list) entries | awk '{ printf "%-18s %s\n", $1, $2 }'; exit 0 ;;
esac

retry=(--retry 3 --retry-delay 30)
curl --help all 2>/dev/null | grep -q -- '--retry-all-errors' && retry+=(--retry-all-errors)

ids=("$@")
[[ ${#ids[@]} -eq 0 ]] && ids=(lineage)
mkdir -p "$dest"
status=0

for id in "${ids[@]}"; do
  line="$(entries | awk -v id="$id" '$1 == id')"
  if [[ -z "$line" ]]; then
    echo "unknown id: $id (see --list)" >&2; status=1; continue
  fi
  read -r _ file sha rest <<<"$line"
  read -r -a urls <<<"$rest"
  out="$dest/$file"

  if [[ -f "$out" && "$(sha256_of "$out")" == "$sha" ]]; then
    echo "ok        $file (already downloaded)"; continue
  fi

  fetched=0
  for url in "${urls[@]}"; do
    echo "fetching  $file from $(echo "$url" | cut -d/ -f3)"
    if curl -fL "${retry[@]}" -C - -o "$out" "$url"; then fetched=1; break; fi
    echo "          source failed; trying the next one" >&2
  done
  if (( !fetched )); then
    echo "incomplete $file - every source failed; run again later to resume" >&2; status=1; continue
  fi

  got="$(sha256_of "$out")"
  if [[ "$got" == "$sha" ]]; then
    echo "ok        $file"
  else
    mv -f "$out" "$out.bad"
    echo "MISMATCH  $file: expected $sha, got $got. Moved to $file.bad - do not flash it." >&2
    status=1
  fi
done
exit "$status"
