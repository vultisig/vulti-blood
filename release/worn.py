"""Whether a finished package has the gold look (decision 110), for release/check.py, which hands over every file it finds in a package; checks/brand.sh holds the tree.

Worn(platform).see(FILE, BYTES)     an icon, by its name or its form, and the extension's popup
Worn.faults(PACKAGES)               what was wrong, and a package in which too few were found: then this has gone blind"""
import hashlib, re, struct, sys, zlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(root / "checks")]
import brand

# How many a whole package of each has: with fewer it is not whole, or its icons have other names now.
LEAST = {"ext": 5, "linux": 9, "windows": 3, "android": 1, "web": 3, "mac": 8}
NAMED = re.compile(r"(^|/)(icon-(16|32|48|128|192|512)\.png|icon\.svg|vultiblood\.(png|svg)|vulti\.ico|[^/]*\.icns)$")
LAUNCHER = "android/ui_shell/res/drawable/ic_launcher_"
# The launcher's colours until then.
WAS = [(0xF2, 0x30, 0x47), (0xB3, 0x12, 0x29), (0xFF, 0xF7, 0xF7)]


def source(rel): return (root / rel).read_bytes()
def ground(): return {c for p in ("background", "foreground") for _, c in brand.colours(source(f"{LAUNCHER}{p}.xml").decode())}


def varint(n):
    out = b""
    while n > 127: out += bytes([n & 127 | 128]); n >>= 7
    return out + bytes([n])


class Worn:
    def __init__(self, platform):
        self.platform, self.bad, self.seen, self.drawn = platform, [], [], {}
        self.popup = self.accents((root / "blood/ext/browser/popup.html").read_text())
        self.ico = self.pictures(source("windows/pkg/vulti.ico"))
        # The tree's own icons are known by their bytes, and were looked at by checks/brand.sh; any other, as Xcode makes them, point by point.
        self.known = {hashlib.sha256(source(f)).digest() for f in brand.FILES if f.endswith((".png", ".ico", ".icns"))}

    @staticmethod
    def accents(t): return [x.lower() for x in re.findall(r"--accent:\s*#(\w{6})", t)]

    @staticmethod
    def pictures(b):
        """Each picture of an .ico as it stands in a program's resources."""
        return [b[at:at + size] for i in range(struct.unpack("<HHH", b[:6])[2]) for size, at in [struct.unpack("<II", b[14 + 16 * i:22 + 16 * i])]]

    def see(self, name, b):
        flat = name.replace("!", "/"); last = flat.split("/")[-1]
        if self.platform not in LEAST: return
        try:
            if NAMED.search(flat): self.icon(name, last, b)
            elif last == "popup.html" and b"--accent" in b:
                self.seen.append(name); said = self.accents(b.decode())
                if said != self.popup: self.bad.append(f"{name}: the popup's accents are {said}, not the app's {self.popup}")
            elif b[:2] == b"MZ" and self.platform == "windows" and not last.startswith(("vulti-mcp", "vulti-native-host")) and not last.endswith(".dll"):
                # An installer and the program have the very pictures of the .ico.
                self.seen.append(name); has = sum(p in b for p in self.ico)
                if has != len(self.ico): self.bad.append(f"{name}: of the icon's {len(self.ico)} pictures it has {has}")
            elif self.platform == "android" and re.search(r"/res/.*\.xml$", flat): self.drawn.setdefault(name.split("!")[0], []).append(b)
            elif self.platform == "mac" and last == "Assets.car": self.bad.append(f"{name}: a compiled catalogue, and the app has none: macOS would show what is in it")
        except (ValueError, KeyError, IndexError, struct.error, zlib.error, UnicodeDecodeError) as e: self.bad.append(f"{name}: an icon that cannot be read ({e})")

    def icon(self, name, last, b):
        self.seen.append(name)
        if hashlib.sha256(b).digest() in self.known: return
        if last.endswith(".svg"):
            said = brand.colours(b.decode())
            if not any(brand.gold(*c) for _, c in said): self.bad.append(f"{name}: no gold in it")
            self.bad += [f"{name}: {x} is not of the gold set" for x, c in said if not brand.of_the_gold(*c)]
            return
        for n, px in enumerate([brand.png(b)] if last.endswith(".png") else brand.ico(b) if last.endswith(".ico") else brand.icns(b)):
            rgb = brand.average(px)
            if not brand.gold(*rgb): self.bad.append(f"{name}: picture {n + 1} is on average rgb{rgb}, not gold")

    def faults(self, packages):
        # Android keeps the launcher's colours as numbers: little-endian in an APK, in a bundle as its own format writes them.
        for name, parts in self.drawn.items():
            b = b"".join(parts); forms = lambda c: [(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]).to_bytes(4, "little"), varint(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2])]
            lacks = [c for c in ground() if not any(f in b for f in forms(c))]; has = [c for c in WAS if any(f in b for f in forms(c))]
            self.seen.append(name + "!")
            if lacks: self.bad.append(f"{name}: the launcher's icon lacks the gold {['#%02x%02x%02x' % c for c in lacks]}")
            if has: self.bad.append(f"{name}: the launcher's icon has the red {['#%02x%02x%02x' % c for c in has]}")
        for p in packages if self.platform in LEAST else []:
            n = sum(s == p or s.startswith((p + "!", p + "/")) for s in self.seen)
            if n < LEAST[self.platform]: self.bad.append(f"{p}: {n} icons found in it, and {LEAST[self.platform]} at least are wanted: not whole, or this check has gone blind")
        return self.bad
