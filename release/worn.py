"""Whether a finished package looks as release/names.py says it has to: Vulti Blood's red, or the released app's gold where it takes that app's place under its name
(decision 108). For release/check.py, which hands over every file it finds in a package; checks/brand.sh holds the same two sets in the tree.

Worn(platform).see(FILE, BYTES)     an icon, by its name or its form, and the extension's popup
Worn.faults(PACKAGES)               what was wrong, and a package in which too few were found: then this has gone blind
What a program draws with is not seen here: names.py --check holds the workspace it was compiled from."""
import hashlib, re, struct, sys, zlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(root / "checks"), str(root / "release")]
import brand, look, names

# How many a whole package of each has: with fewer it is not whole, or its icons have other names now.
LEAST = {"ext": 5, "linux": 9, "windows": 3, "android": 1, "web": 3, "mac": 8}
NAMED = re.compile(r"(^|/)(icon-(16|32|48|128|192|512)\.png|icon\.svg|vultiblood\.(png|svg)|vulti\.ico|[^/]*\.icns)$")
LAUNCHER = "android/ui_shell/res/drawable/ic_launcher_"


def other(want): return "gold" if want == "red" else "red"
def source(rel, want): return ((look.gold if want == "gold" else root) / rel).read_bytes()


def ground(want):
    """The colours that only this set's launcher icon has."""
    of = lambda w: {c for p in ("background", "foreground") for _, c in brand.colours(source(f"{LAUNCHER}{p}.xml", w).decode())}
    return of(want) - of(other(want))


def varint(n):
    out = b""
    while n > 127: out += bytes([n & 127 | 128]); n >>= 7
    return out + bytes([n])


class Worn:
    def __init__(self, platform):
        # The page in a browser is red in every build.
        self.platform, self.want = platform, "red" if platform == "web" else names.look()
        self.main, self.bad, self.seen, self.drawn = brand.SETS[self.want][0], [], [], {}
        popup = (root / "blood/ext/browser/popup.html").read_text()
        self.popup = self.accents(look.dressed("popup.html", popup, self.want))
        self.ico = {w: {p for p in self.pictures(source("windows/pkg/vulti.ico", w))} for w in ("red", "gold")}

        # The tree's own icons are known by their bytes, and were looked at by checks/brand.sh; any other, as Xcode makes them, point by point.
        pictures = [f for f in look.TWINS if f.endswith((".png", ".ico", ".icns"))]
        self.known = {w: {hashlib.sha256(source(f, w)).digest() for f in pictures} for w in ("red", "gold")}
        self.known["red"] |= {hashlib.sha256((root / f).read_bytes()).digest() for f in brand.ALONE if f.endswith(".png")}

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
                if said != self.popup: self.bad.append(f"{name}: the popup's accents are {said}, not the {self.want} {self.popup}")
            elif b[:2] == b"MZ" and self.platform == "windows" and not last.startswith(("vulti-mcp", "vulti-native-host")) and not last.endswith(".dll"):
                # Our two sets by their very pictures: an installer and the program have them as they are in the .ico.
                has = {w: sum(p in b for p in self.ico[w] - self.ico[other(w)]) for w in ("red", "gold")}
                self.seen.append(name)
                if has[self.want] != len(self.ico[self.want] - self.ico[other(self.want)]) or has[other(self.want)]: self.bad.append(f"{name}: of the {self.want} icon's pictures it has {has[self.want]}, of the {other(self.want)} one's {has[other(self.want)]}")
            elif self.platform == "android" and re.search(r"/res/.*\.xml$", flat): self.drawn.setdefault(name.split("!")[0], []).append(b)
            elif self.platform == "mac" and last == "Assets.car" and self.want == "gold": self.bad.append(f"{name}: a compiled catalogue, and the released look has none: macOS would show what is in it")
        except (ValueError, KeyError, IndexError, struct.error, zlib.error, UnicodeDecodeError) as e: self.bad.append(f"{name}: an icon that cannot be read ({e})")

    def icon(self, name, last, b):
        self.seen.append(name); sum_ = hashlib.sha256(b).digest()
        if sum_ in self.known[self.want]: return
        if sum_ in self.known[other(self.want)]: self.bad.append(f"{name}: it is the {other(self.want)} set's, not {self.want}"); return
        if last.endswith(".svg"):
            said = brand.colours(b.decode())
            if not any(self.main(*c) for _, c in said): self.bad.append(f"{name}: no {self.want} in it")
            self.bad += [f"{name}: {x} is not of the {self.want} set" for x, c in said if not brand.SETS[self.want][1](*c)]
            return
        for n, px in enumerate([brand.png(b)] if last.endswith(".png") else brand.ico(b) if last.endswith(".ico") else brand.icns(b)):
            rgb = brand.average(px)
            if not self.main(*rgb): self.bad.append(f"{name}: picture {n + 1} is on average rgb{rgb}, not {self.want}")

    def faults(self, packages):
        # Android keeps the launcher's colours as numbers: little-endian in an APK, in a bundle as its own format writes them.
        for name, parts in self.drawn.items():
            b = b"".join(parts); forms = lambda c: [(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]).to_bytes(4, "little"), varint(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2])]
            lacks = [c for c in ground(self.want) if not any(f in b for f in forms(c))]; has = [c for c in ground(other(self.want)) if any(f in b for f in forms(c))]
            self.seen.append(name + "!")
            if lacks: self.bad.append(f"{name}: the launcher's icon lacks the {self.want} {['#%02x%02x%02x' % c for c in lacks]}")
            if has: self.bad.append(f"{name}: the launcher's icon has the {other(self.want)} {['#%02x%02x%02x' % c for c in has]}")
        for p in packages if self.platform in LEAST else []:
            n = sum(s == p or s.startswith((p + "!", p + "/")) for s in self.seen)
            if n < LEAST[self.platform]: self.bad.append(f"{p}: {n} icons found in it, and {LEAST[self.platform]} at least are wanted: not whole, or this check has gone blind")
        return self.bad
