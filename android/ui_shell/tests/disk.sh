#!/bin/sh
# disk.sh ASSEMBLED_ANDROID [scratch-parent]      the phone's own disk layer (`app.phone.Lent`), in the app as it is assembled, over a folder of its own.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/disk.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cp -R "$from/." "$tmp/"
cp "$here/disk_tests.blood" "$tmp/app/tests/"
# On Linux there is no phone to ask: a test's layer stands for it, which an `extern service` takes from no one.
sed -i.was '/^shareable extern service Java {/,/^}/ { s/^shareable extern service/pub service/; s/priv fn/fn/; s/ = "vulti_phone_[a-z]*"/;/; }' "$tmp/app/core/phone.blood" && rm "$tmp/app/core/phone.blood.was"
# Nor the five functions that Java calls, which ask the real one.
python3 - "$tmp/app/main.blood" "$tmp/app/sheet_host.blood" <<'P'
import sys
for p in sys.argv[1:]:
    keep, inside = [], False
    for line in open(p):
        if line.startswith('@export('):
            while keep and keep[-1].startswith('///'): keep.pop()
            inside = not line.rstrip().endswith(' }')
            continue
        if not inside: keep.append(line)
        elif line == '}\n': inside = False
    open(p, 'w').write(''.join(keep))
P
# And none of the phone's C.
sed -i.was '/^        common: Link {/,/^        }/d' "$tmp/app/package.blood" && rm "$tmp/app/package.blood.was"
cd "$tmp"
blood test app -k "Android's disk" < /dev/null
