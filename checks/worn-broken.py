#!/usr/bin/env python3
"""checks/worn-broken.py    does release/check.py see a finished package whose look is not its name's (release/worn.py)? No app is built: packages are laid here of the tree's
own icons, a program's with the pictures in it, an APK's with its colours as numbers; of both sets, and with one thing of the wrong set in each. Exit 1 if one is not found."""
import io, os, sys, zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]; sys.dont_write_bytecode = True; sys.path[:0] = [str(root / "release"), str(root / "checks")]
import brand, look, worn
bad = 0
POPUP = (root / "blood/ext/browser/popup.html").read_text()


def zipped(files):
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        for n, d in files.items(): z.writestr(n, d)
    return b.getvalue()


def again(b): return b[:33] + b"\0\0\0\4tEXtmade\0\0\0\0" + b[33:]       # the same PNG with a word in it


def laid(platform, want):
    """The files of a package as release/check.py hands them over: {name in the package: bytes}."""
    of = lambda rel: worn.source(rel, want)
    if platform == "ext": return {**{f"icons/icon-{n}.png": of(f"blood/ext/browser/icons/icon-{n}.png") for n in (16, 32, 48, 128)}, "popup.html": look.dressed("popup.html", POPUP, want).encode()}
    if platform == "linux": return {"apps/512/vultiblood.png": of("linux/pkg/files/vultiblood.png"), **{f"apps/{n}/vultiblood.png": of(f"linux/pkg/files/icons/vultiblood-{n}.png") for n in (16, 24, 32, 48, 64, 128, 256)}, "apps/vultiblood.svg": of("linux/pkg/files/icons/vultiblood.svg")}
    if platform == "windows":
        ico = of("windows/pkg/vulti.ico"); program = b"MZ" + b"program".join(worn.Worn.pictures(ico)); return {"nsis/vulti.ico": ico, "nsis/vulti.exe": program, "nsis/setup.exe": program + b"more"}
    if platform == "mac": return {**{f"{x}AppIcon.icns": of(look.MAC) for x in ("Contents/Resources/", "Contents/PlugIns/VultiSafari.appex/Contents/Resources/", "Contents/PlugIns/VultiAutoFill.appex/Contents/Resources/")},
                                     **{"Contents/PlugIns/VultiSafari.appex/Contents/Resources/" + n: b for n, b in laid("ext", want).items()}}
    if platform == "android": return {f"res/drawable/ic_launcher_{p}.xml": b"\x03\0\x08\0" + b"".join((0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]).to_bytes(4, "little") for _, c in brand.colours(of(f"{worn.LAUNCHER}{p}.xml").decode())) for p in ("background", "foreground")}
    return {n: (root / "web-demo/host" / n).read_bytes() for n in ("icon.svg", "icon-192.png", "icon-512.png")}


def said(platform, want, files):
    was = {k: os.environ.get(k) for k in ("VB_KIND", "REPLACES_RELEASED")}; os.environ.update(VB_KIND="release", REPLACES_RELEASED="yes" if want == "gold" else "")
    w = worn.Worn(platform)
    for n, b in files.items(): w.see(f"/p!{n}", b)
    for k, v in was.items(): os.environ.pop(k) if v is None else os.environ.update({k: v})
    return w.faults(["/p"])


def ok(what, good, more=""):
    global bad
    bad += not good; print(f"{what}: {'yes' if good else 'NO ' + str(more)[:300]}")


n = 0
for platform in worn.LEAST:
    for want in ("red", "gold"):
        right, wrong = laid(platform, want), laid(platform, worn.other(want))
        f = said(platform, want, right); ok(f"{platform}, {want}: a whole one is taken", not f, f)
        if platform == "web": continue
        missed = [x for x in right if not said(platform, want, {**right, x: wrong[x]})]; n += len(right)
        ok(f"{platform}, {want}: with any one of its {len(right)} of the other set it is not", not missed, missed)
        f = said(platform, want, wrong); ok(f"{platform}, {want}: nor is the other set whole", bool(f))
        f = said(platform, want, {k: right[k] for k in list(right)[1:]}) if platform != "android" else said(platform, want, {}); ok(f"{platform}, {want}: nor one with an icon less", bool(f))
# A bundle for Play has the colours otherwise.
for want in ("red", "gold"):
    b = lambda w: {"base/res/drawable/a.xml": b"x".join(worn.varint(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]) for c in worn.ground(w))}
    ok(f"android, {want}: a bundle's colours are read", not said("android", want, b(want)) and bool(said("android", want, b(worn.other(want)))))
ok("mac, gold: a compiled catalogue beside the picture is told", bool(said("mac", "gold", {**laid("mac", "gold"), "Contents/Resources/Assets.car": b"BOMStore"})) and not said("mac", "red", {**laid("mac", "red"), "Contents/Resources/Assets.car": b"BOMStore"}))
for want in ("red", "gold"):
    # A picture that is not the tree's, as Xcode's compiler makes them, is looked at point by point.
    more = lambda w: {**laid("linux", want), "apps/24/vultiblood.png": again(worn.source("linux/pkg/files/icons/vultiblood-24.png", w))}
    ok(f"{want}: another drawing in its colour is taken, and one in the other is not", not said("linux", want, more(want)) and bool(said("linux", want, more(worn.other(want)))))
for want in ("red", "gold"):
    sign = lambda w: {**laid("windows", want), "Icon/vulti.ico": worn.source("windows/pkg/vulti.ico", w)}
    ok(f"windows, {want}: the sign in an MSI for Windows' list of programs is looked at", not said("windows", want, sign(want)) and bool(said("windows", want, sign(worn.other(want)))) and bool(said("windows", want, {**sign(want), "Icon/vulti.ico": b""})))
ok("a picture that is none is told", bool(said("ext", "red", {**laid("ext", "red"), "icons/icon-16.png": b"no picture"})))
print(f"worn-broken: {n} single icons changed, {bad} not as they should be"); sys.exit(bad > 0)
