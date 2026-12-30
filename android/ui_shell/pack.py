#!/usr/bin/env python3
"""pack.py apk LINKED STAGE OUT       what aapt2 linked, with STAGE's files (classes.dex, assets/, lib/) after it: an APK to be aligned
pack.py module LINKED STAGE OUT    the same as a bundle's module: aapt2's --proto-format output and STAGE's files where bundletool wants them
pack.py again IN OUT               a zip's entries once more, in the order of their names

Called by apk.sh. The same inputs give the same bytes: names sorted, every entry at SOURCE_DATE_EPOCH (the commit's time, release/lib.sh), no
extra fields, the same deflate. A native library and what aapt2 stored are stored: Android maps them from the package."""
import os, sys, time, zipfile
from pathlib import Path

stamp = time.gmtime(max(int(os.environ["SOURCE_DATE_EPOCH"]), 315532800))[:6]


def put(z, name, data, stored):
    i = zipfile.ZipInfo(name, stamp); i.external_attr = 0o100644 << 16; i.create_system = 3
    i.compress_type = zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED
    z.writestr(i, data, compresslevel=None if stored else 9)


def staged(stage):
    for p in sorted(stage.rglob("*"), key=lambda p: p.relative_to(stage).as_posix()):
        if p.is_symlink(): sys.exit(f"pack: {p} is a link")
        if p.is_file(): yield p.relative_to(stage).as_posix(), p.read_bytes()


def main(a):
    how, out = a[0], Path(a[-1]); names = set()
    with zipfile.ZipFile(out, "w") as z:
        def one(name, data, stored):
            if name in names: sys.exit(f"pack: {name} twice")
            names.add(name); put(z, name, data, stored)
        if how == "again":
            with zipfile.ZipFile(a[1]) as src:
                for i in sorted(src.infolist(), key=lambda i: i.filename):
                    if not i.is_dir(): one(i.filename, src.read(i), i.compress_type == zipfile.ZIP_STORED)
            return
        module = how == "module"
        if how not in ("apk", "module"): sys.exit(__doc__)
        with zipfile.ZipFile(a[1]) as src:
            for i in src.infolist():
                n = i.filename
                if n != "AndroidManifest.xml" and n not in ("resources.arsc", "resources.pb") and not n.startswith("res/"): sys.exit(f"pack: aapt2 linked {n}?")
                one("manifest/" + n if module and n == "AndroidManifest.xml" else n, src.read(i), i.compress_type == zipfile.ZIP_STORED)
        for n, data in staged(Path(a[2])):
            if not (n == "classes.dex" or n.startswith(("assets/", "lib/"))): sys.exit(f"pack: {n} is not for a package")
            one("dex/" + n if module and n == "classes.dex" else n, data, n.startswith("lib/"))


if __name__ == "__main__": main(sys.argv[1:])
