#!/bin/sh
# sheets.sh WORKSPACE [FOLDER]      the tests of the phone's pickers, media jobs, staged files, row holds and frame clock, with made up inputs and layers without a window,
# in a copy of the whole workspace that ios/ui_shell/workspace.sh made. A small one of its own went stale each time these files called one more piece of the app.
# On Linux: a Mac has no UIKit to link them with. As walk.sh does, Apple's marks are taken out of the copy; what of Apple's the tests can reach, and never call, ends them.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$(uname)" = Linux ] || { echo "sheets: on Linux alone" >&2; exit 2; }
assembled=$(cd "${1:?assembled phone workspace}" && pwd)
d=$(mktemp -d "${2:-$PWD}/phone-sheets.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tar -cf - -C "$assembled" --exclude .blood . | tar -xf - -C "$d"
cp "$here/backup_tests.blood" "$d/app/"
cd "$d"
python3 - <<'P'
import re, sys
from pathlib import Path
n = 0
for part in ("shell", "pkg/objc", "pkg/ui", "blood", "apple_glass", "app"):
    for f in Path(part).rglob("*.blood"):
        t = f.read_text(); s = re.sub(r'(?m)^ *@target\(os: "macos"\)\n', "", t)
        if s != t: f.write_text(s); n += 1
if n < 10: sys.exit("sheets: what is Apple's alone is not marked as it was")
NAMES = """CFDataGetLength CFDataReplaceBytes CFRelease DNSServiceBrowse DNSServiceGetAddrInfo DNSServiceProcessResult DNSServiceRefDeallocate DNSServiceRefSockFD
DNSServiceRegister DNSServiceResolve dispatch_async_f dispatch_get_global_queue dispatch_release dispatch_semaphore_signal dispatch_semaphore_wait
vulti_ios_show vulti_ios_came vulti_ios_free vulti_ios_put_away""".split()
p = Path("shell/ui_shell/package.blood"); t = p.read_text()
if t.count('"vulti_ios_show"') != 1: sys.exit("sheets: package.blood is not as it was")
Path("pkg/ui/linux/apple_none.c").write_text("#include <stdlib.h>\n" + "".join(f"void {x}(void);\nvoid {x}(void) {{ abort(); }}\n" for x in NAMES))
p = Path("pkg/ui/package.blood"); t = p.read_text(); i = t.index("linux: Link {")
p.write_text(t[:i] + t[i:].replace('c_sources: [', 'c_sources: ["linux/apple_none.c", ', 1))
P
for how in --dev --release; do
    # By their names: the namespace `app` has every other test of the phone too.
    set --
    for f in hold frame_clock; do
        while IFS= read -r name; do set -- "$@" -k "$name"; done <<N
$(sed -n 's/^test "\(.*\)" {.*/\1/p' "$here/../${f}_tests.blood")
N
    done
    blood test app "$how" "$@"
    blood test app.phone_media app.save_stage "$how" --timeout 300      # whole starts of the app are among them
done
