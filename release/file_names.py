#!/usr/bin/env python3
"""release/file_names.py [TREE]     the file name of every package that a release makes, without building one, each held to release/check.py's rule
(decision 103: the number the systems count by stands in no file's name) and, where a name has a version, to release/version's YY.BUILD.

The lines that make a name are taken out of the packaging scripts themselves and run as they stand, so that a script that changes its names changes this
list. A script that no longer has such a line, or a new one that hands out a package and is not in the list, is a fault: the list is then not whole.
It builds nothing and looks into no package: what is IN one is check.py's, after a build. Exit 1 when there is a fault."""
import os, re, subprocess, sys
from pathlib import Path

root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
# The script; the lines of it that are run first (each must be there once); the names, as the script writes them; what it is called with; whether a version is in it.
ROWS = [
    ("linux/pkg/build.sh", [], ["${name}_${version}_$arch.deb"], [{"arch": "amd64"}, {"arch": "arm64"}], True),
    ("linux/pkg/build.sh", [], ["%{NAME}-%{VERSION}.%{ARCH}.rpm"], [{"arch": "x86_64"}, {"arch": "aarch64"}], True),
    ("release/windows.sh", [r"^file=.*$"], ["$file", "${file%-setup.exe}.msi"], [{"arch": "x64"}, {"arch": "arm64"}], True),
    ("release/android.sh", [r"^slug=.*$"], ["$base.apk", "$bundle.aab"], [{"x64": ""}, {"x64": "yes"}], True),
    ("release/wasm.sh", [], ["vulti-blood-wasm-$VB_VERSION.zip"], [{}], True),
    ("release/extensions.py", [r"^slug = .*$"], ["{slug}-chrome-{version}.zip", "{slug}-edge-{version}.zip", "{slug}-firefox-{version}.xpi", "{slug}-try-{version}.zip"], [{}], True),
    ("release/wear.sh", [], ["watch-unsigned.apk", "watch-unsigned.aab", "watch-mapping.txt"], [{}], False),
    ("release/mac-sign.sh", [r"^image=.*$"], ["$image-local.dmg", "$image.dmg"], [{}], True),
    ("scripts/test-now/mac.sh", [], ["Vulti-Blood-$VERSION-local.dmg"], [{}], True),
    ("release/mac-sign.sh", [r"^image=.*$"], ["$image-local.dmg", "$image.dmg"], [{}], True),
]
# What makes a package for somebody else, under the name it is handed, or builds none that goes out.
NAMED_BY_OTHERS = {"release/build.sh", "release/gate.sh", "release/linux.sh", "release/lib.sh", "release/tools.sh", "release/zip.py", "release/check.py", "release/file_names.py",
                   "linux/pkg/arm64.sh", "windows/pkg/installer.sh", "windows/pkg/msi.py", "android/ui_shell/apk.sh", "android/ui_shell/pack.py", "mac/ui-shell/dmg.sh", "wear/release.sh"}
PACKAGE = re.compile(r"[\w}%)]\.(?:deb|rpm|apk|aab|msi|dmg|zip|xpi|ipa)\b|setup\.exe\b")

faults, made = [], []
said = dict(l.split("=", 1) for l in (root / "release/version").read_text().splitlines() if re.match(r"[A-Z]+=", l))
VERSION, BUILD = said["VERSION"], said["BUILD"]


def sh(script, env):
    r = subprocess.run(["sh", "-c", 'set -eu; vb_root="$1"; . "$1/release/lib.sh"; VERSION=$VB_VERSION version=$VB_VERSION BUILD=$VB_BUILD; ' + script, "sh", str(root)],
                       capture_output=True, text=True, env={**{k: v for k, v in os.environ.items() if not k.startswith(("VB_", "VULTI_", "REPLACES_"))}, "VB_KIND": "release", **env})
    if r.returncode: raise ValueError(r.stderr.strip()[:200])
    return r.stdout.splitlines()


name = sh("vb_name NAME", {})[0]
linux = re.search(r'(?m)^pub const ENTRY: str = "([a-z-]*)"$', (root / "linux/ui_shell/on_linux/host_linux.blood").read_text())
for script, lines, names, calls, numbered in ROWS:
    text = (root / script).read_text(); first = []
    for l in lines:
        hit = re.findall("(?m)" + l, text)
        if len(hit) != 1: faults.append(f"{script}: {len(hit)} lines are like {l}, not one")
        else: first.append(hit[0])
    gone = [n for n in names if n not in text]
    for n in gone: faults.append(f"{script}: does not make {n} any more; release/file_names.py must learn its new name")
    if gone or len(first) != len(lines): continue
    for call in calls:
        try:
            if script.endswith(".py"):
                at = {"re": re, "name": name, "version": VERSION}; exec("\n".join(first), at)
                got = [n.format(**{k: at[k] for k in ("slug", "version")}) for n in names]
            else:
                said_name = linux[1] if script.startswith("linux/") and linux else name
                plain = [n.replace("%{NAME}", "$name").replace("%{VERSION}", "$version").replace("%{ARCH}", "$arch") for n in names]
                got = sh("\n".join([*first, *(f'printf "%s\\n" "{n}"' for n in plain)]), {"name": said_name, **call})
        except ValueError as e: faults.append(f"{script}: {e}"); continue
        for n in got:
            made.append(n)
            if re.search(rf"(?<![0-9A-Za-z]){BUILD}(?![0-9A-Za-z])", n): faults.append(f"{script}: {n}: its name holds {BUILD}, which is for the systems; people call it {VERSION}")
            if numbered and not re.search(rf"(?<![0-9.]){re.escape(VERSION)}(?![0-9]|\.[0-9])", n): faults.append(f"{script}: {n}: its name does not say {VERSION}")
listed = {r[0] for r in ROWS} | NAMED_BY_OTHERS
for d in ("release", "linux/pkg", "windows/pkg", "scripts/test-now", "wear", "mac/ui-shell", "android/ui_shell"):
    for f in sorted((root / d).iterdir()):
        rel = f.relative_to(root).as_posix()
        if f.suffix not in (".sh", ".py") or rel in listed: continue
        code = "\n".join(l for l in f.read_text().splitlines() if not l.lstrip().startswith("#"))
        if PACKAGE.search(code) and re.search(r"(VERSION|BUILD)\b", code): faults.append(f"{rel}: speaks of a package and a version and is not in release/file_names.py")
for n in made: print(f"  {n}")
for f in faults: print("file_names: " + f)
print(f"file_names: {len(made)} names of {len(ROWS)} rows, {len(faults)} faults")
sys.exit(1 if faults or not made else 0)
