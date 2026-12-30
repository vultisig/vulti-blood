#!/usr/bin/env python3
"""This app and the released one installed side by side (decision 73): what they share, and who opens a link when the person never chose.
  side.py RELEASED OURS     each a .deb or a folder that one is unpacked in; nothing is installed. Needs dpkg-deb, desktop-file-utils, libglib2.0-bin and xdg-utils"""
import os, re, subprocess as sp, sys, tempfile
from pathlib import Path
bad = 0
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"))
with tempfile.TemporaryDirectory() as t:
    T = Path(t); R, B = T / "r", T / "b"
    for deb, to in zip(sys.argv[1:3], (R, B)): sp.run(["cp", "-r", deb, to] if os.path.isdir(deb) else ["dpkg-deb", "-x", deb, to], check=True)
    # The released package puts its desktop file in place when it is installed, from its own folder (packaging/linux/postinst).
    theirs = next(R.rglob("packaging/vulti.desktop")); ours = list((B / "usr/share/applications").glob("*.desktop"))
    names = lambda d: {str(p.relative_to(d)) for p in d.rglob("*") if not p.is_dir()}
    ok("no file of both", not names(R) & names(B), names(R) & names(B)); ok("one desktop file", len(ours) == 1, ours)
    text = lambda p: p.read_text(); field = lambda p, k: re.findall(rf"^{k}=(.*)$", text(p), re.M)
    for k in ("Exec", "Icon", "StartupWMClass", "Name"): ok(f"another {k}", field(theirs, k) != field(ours[0], k), field(theirs, k))
    apps = T / "share/applications"; apps.mkdir(parents=True)
    # An entry whose program is not there is passed over.
    for p in (theirs, ours[0]): (apps / p.name).write_text(re.sub(r"(?m)^Exec=.*$", "Exec=/bin/true %u", text(p)))
    sp.run(["update-desktop-database", apps], check=True); env = dict(PATH=os.environ["PATH"], HOME=t, XDG_DATA_HOME=t + "/home", XDG_CONFIG_HOME=t + "/config", XDG_DATA_DIRS=t + "/share")
    kinds = [k for k in ";".join(field(theirs, "MimeType")).split(";") if k]; ok("the released app opens something", bool(kinds))
    for k in kinds:
        a = sp.run(["gio", "mime", k], env=env, capture_output=True, text=True).stdout.split("\n")[0].split(": ")[-1]; b = sp.run(["xdg-mime", "query", "default", k], env=env, capture_output=True, text=True).stdout.strip()
        ok(f"nobody chose: {k} stays with the released app", (a, b) == ("vulti.desktop", "vulti.desktop"), (a, b))
sys.exit(1 if bad else 0)
