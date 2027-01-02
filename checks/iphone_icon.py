#!/usr/bin/env python3
"""iphone_icon.py project FOLDER     prints "gold" or "red" and the picture that the phone's Xcode project in FOLDER (ios/lab/project.sh's "xcode") takes as the app's icon
iphone_icon.py app APP              refuses a built iPhone app whose icon is not the released app's gold: for a build under the released name

The colour is read out of the picture, whatever its file is called. In a built app those are the AppIcon*.png that actool lays beside Assets.car; it takes them from
the same source, and Assets.car itself only a Mac can read. Needs no library. ios/lab/check.sh asks the first, scripts/test-now/iphone-release.sh the second."""
import json, re, struct, sys, zlib
from pathlib import Path

sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
import brand


def plain(b):
    """(a PNG as everyone writes it, whether red and blue are exchanged in it): Xcode's own kind has a chunk CgBI first, no zlib frame, and blue before red."""
    if b[:8] != b"\x89PNG\r\n\x1a\n": raise ValueError("no PNG")
    at, parts, data, apple = 8, [], b"", False
    while at < len(b):
        n, kind = struct.unpack(">I4s", b[at:at + 8]); body = b[at + 8:at + 8 + n]; at += 12 + n
        if kind == b"CgBI": apple = True
        elif kind == b"IDAT": data += body
        else: parts.append((kind, body))
    if not apple: return b, False
    parts.insert(-1, (b"IDAT", zlib.compress(zlib.decompressobj(-15).decompress(data), 1)))
    return b[:8] + b"".join(struct.pack(">I", len(x)) + k + x + struct.pack(">I", zlib.crc32(k + x)) for k, x in parts), True


def average(b):
    b, turned = plain(b); c = brand.average(brand.png(b)); return c[::-1] if turned else c


def picture(path):
    """The average colour of a catalogue's pictures, or of an .icon's ground."""
    if path.suffix == ".icon":
        got = [tuple(round(float(x) * 255) for x in m) for m in re.findall(r"srgb:([\d.]+),([\d.]+),([\d.]+)", json.dumps(json.loads((path / "icon.json").read_text())["fill-specializations"][0]))]
    else: got = [average(p.read_bytes()) for p in sorted(path.glob("AppIcon.appiconset/*.png"))]
    if not got: raise ValueError(f"no picture in {path}")
    return tuple(sum(c[i] for c in got) // len(got) for i in range(3))


def named(yml):
    """The one picture that project.yml names."""
    got = re.findall(r"(?m)^ *- path: (\S*(?:\.icon|\.xcassets))$", Path(yml).read_text())
    if len(got) != 1: raise ValueError(f"{yml} names {len(got)} pictures, not one: {got}")
    return got[0]


def colour(c): return "gold" if brand.gold(*c) else "red"


def app(folder):
    """The faults of a built app's icon, as lines."""
    got = sorted(Path(folder).glob("AppIcon*.png")); bad = []
    if not got: return [f"no AppIcon*.png in {folder}: its icon was not looked at"]
    for p in got:
        try:
            c = average(p.read_bytes())
            if not brand.gold(*c): bad.append(f"{p.name} is on average rgb{c}, not the released app's gold")
        except (ValueError, KeyError, IndexError, struct.error, zlib.error, UnboundLocalError) as e: bad.append(f"{p.name}: an icon that cannot be read ({e})")
    return bad


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("project", "app"): sys.exit(__doc__)
    if sys.argv[1] == "project": at = Path(sys.argv[2]); n = named(at / "project.yml"); print(colour(picture(at / n)), n); sys.exit()
    bad = app(sys.argv[2]); print("\n".join(f"iphone_icon: {x}" for x in bad) or "iphone_icon: gold"); sys.exit(bool(bad))
