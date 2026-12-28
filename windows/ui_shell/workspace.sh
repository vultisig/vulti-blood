#!/bin/bash
# workspace.sh FOLDER      blood/ui_app's workspace, made the Windows app's: the same screens and core, with what only Windows has in place of the stand-ins.
# Needs what blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE). UI_REV: the toolkit's commit; UI_TREE=1: the checkout as it lies there.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$(cd "$here/../.." && pwd)
"$root/blood/ui_app/workspace.sh" "$to" >&2; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then rm -rf "$to/pkg/ui"; cp -R "$BLOOD_SRC/pkg/ui" "$to/pkg/ui"; fi
cp "$here"/*.blood "$to/app/core/"
# Three calls of POSIX in core/ that std has not on Windows (win.blood says what stands in; reports/windows/plan.md asks core/'s owner for a seam).
sed -i 's/std\.os\.save_atomic(/app.win.save_atomic(/g; s/std\.os\.rmdir(/app.win.rmdir(/g; s/if mode != 384 { std\.os\.fchmod(fd\.borrow()\.raw_fd(), mode)? }; /let _ = mode; /' "$to"/app/core/*.blood
if grep -nE 'std\.os\.(save_atomic|rmdir|fchmod)\(' "$to"/app/core/*.blood | grep -v '//' >&2; then echo "a call that Windows has not is left" >&2; exit 1; fi
cp "$here"/shell/*.blood "$to/shell/ui_shell/"
# The names of Windows that these files call.
for p in "$to/app/package.blood" "$to/shell/ui_shell/package.blood"; do sed -i '0,/symbols: \[/s//symbols: ["vw_*", "vd_*", "vs_*", "CreateMutexA", "GetLastError", "FindWindowA", "ShowWindow", "SetForegroundWindow", "IsIconic", "CreateEventW", "SetEvent", "ResetEvent", "WaitForSingleObject", /' "$p"; done
# A bell is an event of the kernel's here, which Blood's code reaches by a service of its own; on the other systems it is a file of std.os.Libc's. So whoever
# holds that one is given this one beside it.
python3 - "$to" <<'P'
import re, sys
from pathlib import Path
for d in ["app", "shell/ui_shell"]:
    for f in Path(sys.argv[1], d).rglob("*.blood"):
        t = f.read_text()
        n = re.sub(r"\bstd\.os\.Libc\b(?!\.|, ui_shell\.bell)", "std.os.Libc, ui_shell.bell.Events", t)
        if n != t: f.write_text(n)
P
# C beside it: two names of the core's.
mkdir -p "$to/app/win"; cp "$here"/c/*.c "$to/app/win/"
python3 - "$to/app/package.blood" <<'P'
import sys
p = sys.argv[1]; t = open(p).read(); at = t.rindex("] }")
open(p, "w").write(t[:at] + '], windows: Link { c_sources: ["win/posix.c", "win/hypotf.c", "win/system.c", "win/keys.c", "win/door.c", "win/shared.c"], libs: ["bcryptprimitives", "user32", "ole32", "shell32", "shlwapi", "secur32", "wtsapi32", "uuid", "ncrypt", "bcrypt", "crypt32", "runtimeobject", "ws2_32", "netapi32"], ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] } }' + t[at + 3:])
P
