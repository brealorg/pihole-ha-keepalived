#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

for script in \
    "$ROOT/primary/check-pihole-stack" \
    "$ROOT/secondary/check-pihole-stack" \
    "$ROOT/optional/unifi/dns-redirect-port-53.sh"
do
    sh -n "$script"
done

python3 - "$ROOT" <<'PY'
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
required = {
    "monitoring/blackbox.yml",
    "monitoring/compose.yml",
    "monitoring/prometheus.yml",
    "monitoring/rules.yml",
    "optional/unifi/dns-redirect-port-53.sh",
    "primary/check-pihole-stack",
    "primary/keepalived.conf",
    "primary/unbound/pi-hole.conf",
    "secondary/.env.example",
    "secondary/check-pihole-stack",
    "secondary/compose.yml",
    "secondary/keepalived.conf",
    "secondary/unbound/forward-records.conf",
    "sync/compose.yml",
}

missing = sorted(path for path in required if not (root / path).is_file())
if missing:
    raise SystemExit("missing required files: " + ", ".join(missing))

for forbidden in (".env", "secrets/primary", "secrets/replicas"):
    matches = [p for p in root.rglob("*") if p.is_file() and str(p.relative_to(root)).endswith(forbidden)]
    matches = [p for p in matches if p.name != ".env.example"]
    if matches:
        raise SystemExit("forbidden secret-bearing file: " + str(matches[0].relative_to(root)))

patterns = {
    "private key": re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----|AGE-" + r"SECRET-KEY"),
    "email address": re.compile(r"(?i)\\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}\\b"),
    "MAC address": re.compile(r"(?i)(?<![0-9a-f])(?:[0-9a-f]{2}:){5}[0-9a-f]{2}(?![0-9a-f])"),
    "user home path": re.compile(r"/(?:ho" + r"me|Users)/[^/\\s]+"),
}

for path in sorted(p for p in root.rglob("*") if p.is_file() and ".git" not in p.parts):
    text = path.read_text(errors="replace")
    for label, pattern in patterns.items():
        if pattern.search(text):
            raise SystemExit(f"possible {label}: {path.relative_to(root)}")

print("REQUIRED_FILES=PASS")
print("SECRET_BEARING_FILES=ABSENT")
print("IDENTIFIER_SCAN=PASS")
PY

printf '%s\n' 'SHELL_SYNTAX=PASS'
printf '%s\n' 'RESULT=PIHOLE_HA_REPOSITORY_STATIC_VALIDATION_PASS'
