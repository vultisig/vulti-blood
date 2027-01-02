#!/usr/bin/env python3
"""guards.py     the two scripts that build for an iPhone with an id of their own, ios/ext/build.sh and ios/ui_shell/build.sh, to where they look at the names, on Linux.

The names are made by release/names.py for each kind of build; the compilers, Apple's tools and the Blood library are stand-ins, which put the names that they are given
into what they make. Each script has to go on with the id that belongs to its kind of build, and to refuse every other for that reason; and the extensions, once made, may
hold no name of another app."""
import os, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; d = Path(tempfile.mkdtemp(prefix="guards.", dir=os.environ.get("TMPDIR"))); faults = 0
tree = d / "tree"; tree.mkdir()
for f in ("release", "ios", "checks/notices", "apple-store", "mac/ui-shell/keys", "mac/ui-shell/no_dumps_apple.c", "blood/ui_app/core/own_name.blood"):
    (tree / f).parent.mkdir(parents=True, exist_ok=True); (shutil.copytree if (root / f).is_dir() else shutil.copy)(root / f, tree / f)
# What a workspace is here: the names of this build, and no more. WRITE gives another id than the build's own.
made = '''set -eu
to=$1; mkdir -p "$to"; here=$(cd "$(dirname "$0")/../.." && pwd); mkdir -p "$to/%sapp/core"
for k in NAME ID SHARED TEAM PHONE_ID PHONE_SHARED; do
    v=$(python3 -B "$here/release/names.py" --say $k); [ $k != PHONE_ID ] || v=${WRITE:-$v}
    echo "pub const $k: str = \\"$v\\""; done > "$to/%sapp/core/own_name.blood"
'''
(tree / "ios/ui_shell/workspace.sh").write_text("#!/bin/sh\n" + made % ("", "") + "mkdir -p \"$to/pkg/ui\"\n")
(tree / "ios/ext/lib.sh").write_text("#!/bin/sh\n" + made % ("ws/", "ws/") + '''f=$to/ws/app/core/own_name.blood; s=$(sed -n 's/^pub const PHONE_SHARED: str = "\\(.*\\)"$/\\1/p' "$f"); sed -i "s/^pub const SHARED: .*/pub const SHARED: str = \\"$s\\"/" "$f"
printf '%s\\0%s\\0' "$s" "${MORE:-}" > "$to/libvulti_fill.a"; : > "$to/vulti_fill.h"
''')
(tree / "ios/ui_shell/check-device.sh").write_text("#!/bin/sh\necho 'guards: went on' >&2; exit 9\n")
for f in ("checks/notices/parts.py", "apple-store/privacy.py"): (tree / f).write_text("")
for f in (tree / "ios").rglob("*.sh"): f.chmod(0o755)
b = d / "bin"; b.mkdir(); sdk = d / "sdk/System/Library/Frameworks/AuthenticationServices.framework/Headers"; sdk.mkdir(parents=True)
import re
(sdk / "ASCredentialProviderViewController.h").write_text("\n".join(re.findall(r"\b\w+:", (root / "ios/ext/build.sh").read_text())))
(b / "xcrun").write_text(f'''#!{sys.executable}
import sys
from pathlib import Path
a = sys.argv[1:]
if "--show-sdk-path" in a: print("{d}/sdk")
elif "-o" in a: Path(a[a.index("-o") + 1]).write_bytes(b"".join(Path(x).read_bytes() for x in a if x.endswith((".a", ".m", "/VultiFill")) and Path(x).is_file()))
elif "nm" in a: print("_OBJC_CLASS_$_VultiAutoFill\\n_OBJC_CLASS_$_VultiShare" if "-u" not in a else "")
''')
(b / "stat").write_text("#!/bin/sh\necho 1\n"); (b / "plutil").write_text("#!/bin/sh\nexit 0\n")
for f in b.iterdir(): f.chmod(0o755)
clean = {k: v for k, v in os.environ.items() if not k.startswith(("VB_", "VULTI", "REPLACES"))} | {"PATH": f"{b}:{os.environ['PATH']}"}
TRUE = {"VB_KIND": "release", "VB_GATE": "1", "VB_FOR": "ios", "REPLACES_RELEASED": "yes", "VULTI_TEAM": "5BP27CHH4Y", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-"}
OVER, TRY = {"VB_KIND": "test", "VB_OVER_INSTALLED": "yes"}, {"VB_KIND": "test", "VB_TRIAL": "upgrade"}
ID = "does not go with REPLACES_RELEASED"
CASES = [("in the released app's place", TRUE, {}, None), ("the test build over Vulti Blood", OVER, {}, None), ("the rehearsal", TRY, {}, None),
         ("the released app's id without the switch", OVER, {"WRITE": "org.vulti.app"}, ID), ("the experiment's id with the switch", TRUE, {"WRITE": "org.vulti.blood"}, ID), ("the rehearsal's id with the switch", TRUE, {"WRITE": "org.vulti.blood.upgrade"}, ID),
         ("an id below the released app's, with the switch", TRUE, {"WRITE": "org.vulti.app.beta"}, ID), ("the same without", OVER, {"WRITE": "org.vulti.app.beta"}, ID), ("an id that only begins like the released app's", TRUE, {"WRITE": "org.vulti.apple"}, ID),
         ("an id that only begins like the experiment's", OVER, {"WRITE": "org.vulti.bloodhound"}, ID), ("none of ours", OVER, {"WRITE": "org.example.one"}, ID)]
EXT = [("a name of the experiment in the extensions, in the released app's place", TRUE, {"MORE": "243DQ8379V.org.vulti.blood.shared"}, "a name of another app is in it"), ("the Mac's group there", TRUE, {"MORE": "org.vulti.shared"}, "a name of another app is in it"),
       ("a name of the released app in the experiment's extensions", OVER, {"MORE": "org.vulti.app.shared"}, "a name of another app is in it"), ("the released app's team there", TRY, {"MORE": "5BP27CHH4Y"}, "a name of another app is in it")]
n = 0
try:
    for script, cases, on in (("ios/ext/build.sh", CASES + EXT, "build: not signed"), ("ios/ui_shell/build.sh", CASES, "guards: went on")):
        for what, kind, more, why in cases:
            n += 1; r = subprocess.run(["sh", str(tree / script), "device", str(d / f"out{n}")], env={**clean, **kind, **more}, capture_output=True, text=True); text = r.stdout + r.stderr
            good = on in text and ID not in text if why is None else why in text and on not in text and r.returncode
            print(f"{'goes on' if why is None else 'refused'}: {script}: {what}" if good else f"NO: {script}: {what}: exit {r.returncode}\n{text[-900:]}"); faults += not good
    r = subprocess.run(["sh", str(tree / "ios/ui_shell/build.sh"), "sim", str(d / "sim")], env={**clean, **TRUE}, capture_output=True, text=True); good = r.returncode and "no simulator gets the released app's id" in r.stderr
    print("refused: ios/ui_shell/build.sh: the released app's id for a simulator" if good else f"NO: the released app's id for a simulator: {r.stderr[-600:]}"); faults += not good
finally: shutil.rmtree(d)
print("guards: faults", faults); sys.exit(faults > 0)
