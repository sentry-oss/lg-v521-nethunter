# Sourced by the hooks in this folder: sets PY to a working Python 3.8+ interpreter.
# Checking for a real interpreter matters on Windows, where "python3" may be a Store stub.
PY=
for candidate in python3 python py; do
  if command -v "$candidate" >/dev/null 2>&1 &&
     "$candidate" -c 'import sys; sys.exit(sys.version_info < (3, 8))' >/dev/null 2>&1; then
    PY=$candidate
    break
  fi
done
if [ -z "$PY" ]; then
  echo "pii-scan: Python 3.8+ not found, so the PII check cannot run. Install Python and retry." >&2
  exit 1
fi
SCAN="$(git rev-parse --show-toplevel)/tools/pii_scan.py"
