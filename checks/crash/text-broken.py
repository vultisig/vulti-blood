#!/usr/bin/env python3
"""text-broken.py [PROGRAM WITH THE TEXT, PROGRAM WITHOUT IT]      does release/check.py see the crash text in a package (decision 116)?

Made-up packages that hold a program with one place of a trap in it, packed as each platform packs: each has to be refused for that, and the same without the place may
not be. With two real programs, built with and without --strip-blame, those are looked at as well. And every script that packages asks for --strip-blame."""
import gzip, io, lzma, re, subprocess, sys, tarfile, tempfile, zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]; bad = 0
body = lambda text: b"\x7fELF" + bytes(64) + b"\0app.draw_item#0123456789ab\0" + text + b"\0" + bytes(64)
WITH, WITHOUT, WORDS = body(b"app/screens/item.blood:101"), body(b"com.vulti.blood:host org.vulti.blood"), b"`std/text/f32.blood`, line 7; std/text/f32.blood:7\n"


def zipped(b):
    o = io.BytesIO(); z = zipfile.ZipFile(o, "w", zipfile.ZIP_DEFLATED); z.writestr("lib/arm64-v8a/libapp.so", b); z.close(); return o.getvalue()


def tarred(b):
    o = io.BytesIO(); t = tarfile.open(fileobj=o, mode="w"); i = tarfile.TarInfo("vulti-agent/bin/vulti-agent"); i.size = len(b); t.addfile(i, io.BytesIO(b)); t.close(); return gzip.compress(o.getvalue())


def told(name, b, want):
    global bad
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / name; f.write_bytes(b)
        r = subprocess.run([sys.executable, str(root / "release/check.py"), "linux", str(f)], capture_output=True, text=True)
    ok = ("has the crash text" in r.stdout + r.stderr) == want and r.returncode in (0, 1); bad += not ok
    print(("ok   " if ok else "WRONG"), name, "with the text: refused" if want else "without it: not for that" if ok else "", "" if ok else (r.stdout + r.stderr)[-400:])


for name, pack in (("vulti-ui", bytes), ("app.apk", zipped), ("agent.tar.gz", tarred), ("data.xz", lzma.compress)): told(name, pack(WITH), True); told(name, pack(WITHOUT), False)
told("THIRD-PARTY-NOTICES.md", WORDS, False)
# The word of BUILT-WITH, which alone tells for a web program: none wanted, and "in it" for the Wear app and the web app of 27.8.
for kind, word, bad_ in (("web", "none", True), ("web", "in it", False), ("web", None, True), ("linux", "none", False), ("linux", "in it", True), ("wear", "in it", False), ("wear", "none", True)):
    with tempfile.TemporaryDirectory() as d:
        x = Path(d) / "x"; x.write_bytes(WITHOUT); f = Path(d) / "BUILT-WITH"; f.write_text("blood=x\n" + (f"crash_text={word}\n" if word else "")); t = subprocess.run([sys.executable, str(root / "release/check.py"), kind, str(f), str(x)], capture_output=True, text=True).stdout
    ok = ("BUILT-WITH: crash text" in t) == bad_; bad += not ok; print("ok   " if ok else "WRONG", kind, "says", word, "" if ok else t[-300:])
if len(sys.argv) == 3: told("real-with", Path(sys.argv[1]).read_bytes(), True); told("real-without", Path(sys.argv[2]).read_bytes(), False)
# Who packages: every `blood build` of a program or library in these has the flag, or stands here with why not.
SCRIPTS = ("release/android.sh release/windows.sh linux/ui_shell/build.sh linux/ui_shell/helpers.sh windows/ui_shell/helpers.sh mac/ui-shell/app.sh mac/ui-shell/helpers.sh mac/ui-shell/extensions/build.sh "
           "mac/ui-shell/extensions/fill/lib.sh mac/ext/one/build.sh mac/ext/plugins.sh ios/ext/lib.sh ios/lab/project.sh ios/ui_shell/build.sh mac/blood-ffi/build.sh web-demo/build.sh").split()
for s in SCRIPTS:
    for n, l in enumerate((root / s).read_text().splitlines(), 1):
        for m in re.finditer(r"\bblood build (?!--std-store)[^&|;>\n]*", l.split("#")[0] if l.lstrip().startswith("#") else l):
            c = m.group(0)
            if "--emit ir" in c or "--emit staticlib,ir" in c or "--symbols" in c or "`" in c or "BLOOD_STD_STORE" in l: continue
            if "--strip-blame" not in c: bad += 1; print(f"WRONG {s}:{n}: packages, and keeps the crash text: {c[:100]}")
for s in "linux windows android mac".split():      # wear and wasm: from 27.9 (release/wear.sh, wasm.sh)
    if "VB_PACKAGED=yes; export VB_PACKAGED" not in (root / f"release/{s}.sh").read_text(): bad += 1; print(f"WRONG release/{s}.sh does not set VB_PACKAGED")
print(f"{bad} wrong"); sys.exit(bad > 0)
