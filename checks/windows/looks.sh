#!/bin/bash
# looks.sh PROGRAMS OUT      in Git Bash on a real Windows: looks.ps1 over the made-up vault of blood/ui_app/walk.sh. The pictures go to OUT, and into the log as base64 (`look NAME ...`), for who
# can read the log alone: grep '^look list ' | cut -d' ' -f3 | base64 -d.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); mkdir -p "$2"; o=$(cd "$2" && pwd); export VULTI_TEST_KEYS=1; R=$root/reports/handoff/mac/first-build-probe-3/scripts
mkdir "$t/v"; "$p/vulti.exe" plain "$(cygpath -m "$t/v/42-totp.png")"; for s in "$root/blood/ui_app/scripts/create.txt" "$R/login.txt" "$R/items.txt"; do "$p/vulti.exe" walk "$(cygpath -m "$t/v")" "$(cygpath -m "$s")" 2>&1 | grep '^FAIL'; done
timeout 400 powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$(cygpath -w "$here/looks.ps1")" "$(cygpath -w "$p/vulti.exe")" "$(cygpath -w "$t/v")" "$(cygpath -w "$o")" | tr -d '\r' | tee "$t/said"
for f in "$o"/*.png; do n=$(basename "$f" .png); base64 -w 3000 "$f" | sed "s/^/look $n /"; done; r=1; grep -q ' good, 0 bad' "$t/said" && r=0; tail -1 "$t/said"; rm -rf "$t"; exit $r
