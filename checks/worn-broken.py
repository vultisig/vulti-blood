#!/usr/bin/env python3
"""checks/worn-broken.py    does release/check.py see a finished package whose look is not the gold one (release/worn.py)? No app is built: packages are laid here of the
tree's own icons, a program's with the pictures in it, an APK's with its colours as numbers, and with one red thing in each. Exit 1 if one is not found."""
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]; sys.dont_write_bytecode = True; sys.path[:0] = [str(root / "release"), str(root / "checks")]
import brand, worn
text = (root / "checks/brand-broken.py").read_text().split("\nBROKEN = [")[0]
made = {"__file__": str(root / "checks/brand-broken.py")}; exec(text, made)          # its red icons, without its run
red, ico, icns = made["red"], made["ico"], made["icns"]
bad = n = 0
POPUP = (root / "blood/ext/browser/popup.html").read_bytes(); of = worn.source
def again(b): return b[:33] + b"\0\0\0\4tEXtmade\0\0\0\0" + b[33:]       # the same PNG with a word in it
def numbers(cs, how=lambda v: v.to_bytes(4, "little")): return b"\x03\0\x08\0" + b"".join(how(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]) for c in cs)


def laid(platform):
    """The files of a package as release/check.py hands them over: {name in the package: bytes}."""
    if platform == "ext": return {**{f"icons/icon-{k}.png": of(f"blood/ext/browser/icons/icon-{k}.png") for k in (16, 32, 48, 128)}, "popup.html": POPUP}
    if platform == "linux": return {"apps/512/vultiblood.png": of("linux/pkg/files/vultiblood.png"), **{f"apps/{k}/vultiblood.png": of(f"linux/pkg/files/icons/vultiblood-{k}.png") for k in (16, 24, 32, 48, 64, 128, 256)}, "apps/s/vultiblood.svg": of("linux/pkg/files/icons/vultiblood.svg")}
    if platform == "windows": i = of("windows/pkg/vulti.ico"); program = b"MZ" + b"program".join(worn.Worn.pictures(i)); return {"nsis/vulti.ico": i, "nsis/vulti.exe": program, "nsis/setup.exe": program + b"more"}
    if platform == "mac": return {**{f"{x}AppIcon.icns": of("mac/ui-shell/AppIcon.icns") for x in ("Contents/Resources/", "Contents/PlugIns/VultiSafari.appex/Contents/Resources/", "Contents/PlugIns/VultiAutoFill.appex/Contents/Resources/")}, **{"Contents/PlugIns/VultiSafari.appex/Contents/Resources/" + k: b for k, b in laid("ext").items()}}
    if platform == "android": return {"res/drawable/a.xml": numbers(worn.ground())}
    return {k: of("web-demo/host/" + k) for k in ("icon.svg", "icon-192.png", "icon-512.png")}


def wrong(name, b):
    """The same file, red."""
    if name.endswith(".png"): return red()
    if name.endswith(".ico"): return ico()
    if name.endswith(".icns"): return icns()
    if name.endswith(".svg"): return b.replace(b"#f0c180", b"#f23047")
    if name.endswith(".html"): return b.replace(b"--accent: #7d581d", b"--accent: #b4122a")
    if name.endswith(".xml"): return numbers(worn.WAS)
    return b"MZ" + red()


def said(platform, files):
    w = worn.Worn(platform)
    for k, b in files.items(): w.see(f"/p!{k}", b)
    return w.faults(["/p"])


def ok(what, good, more=""):
    global bad
    bad += not good; print(f"{what}: {'yes' if good else 'NO ' + str(more)[:300]}")


for platform in worn.LEAST:
    right = laid(platform); f = said(platform, right); ok(f"{platform}: a whole one is taken", not f, f)
    missed = [x for x in right if not said(platform, {**right, x: wrong(x, right[x])})]; n += len(right); ok(f"{platform}: with any one of its {len(right)} in red it is not", not missed, missed)
    less = {k: right[k] for k in list(right)[1:]}; ok(f"{platform}: nor one with an icon less", bool(said(platform, less)))
ok("android: a bundle's colours are read", not said("android", {"base/res/a.xml": numbers(worn.ground(), worn.varint)}) and bool(said("android", {"base/res/a.xml": numbers([*worn.ground(), worn.WAS[0]], worn.varint)})))
ok("mac: a compiled catalogue is told", bool(said("mac", {**laid("mac"), "Contents/Resources/Assets.car": b"BOMStore"})))
ok("another drawing in gold is taken", not said("linux", {**laid("linux"), "apps/24/vultiblood.png": again(of("linux/pkg/files/icons/vultiblood-24.png"))}))
ok("windows: the sign in an MSI is looked at", not said("windows", {**laid("windows"), "Icon/vulti.ico": of("windows/pkg/vulti.ico")}) and bool(said("windows", {**laid("windows"), "Icon/vulti.ico": ico()})))
ok("a picture that is none is told", bool(said("ext", {**laid("ext"), "icons/icon-16.png": b"no picture"})))
print(f"worn-broken: {n} single icons changed, {bad} not as they should be"); sys.exit(bad > 0)
