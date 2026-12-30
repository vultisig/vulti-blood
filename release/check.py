#!/usr/bin/env python3
"""release/check.py PLATFORM PATH...    is a built package fit to be a release?

Every file of every PATH is searched, packages inside packages too (zip, apk, aab, jar, deb, rpm, tar, gz, xz, and zlib
streams of 1 KiB or more), for each needle of release/forbidden.tsv that is for PLATFORM, as ASCII and as UTF-16LE.
Then what only the package's own form can say: an Android manifest that can be debugged or is a test's, a version that
is not release/version's, an Apple bundle with get-task-allow.

Exit 0: none found. 1: something found, each printed with the file it is in. 2: it could not look.
--must-find N: the other way round, for the check of this check: exit 0 only if at least N different needles ARE found
(a test build, which has them)."""
import gzip, io, lzma, os, re, subprocess, sys, tarfile, tempfile, zipfile, zlib
from pathlib import Path

here = Path(__file__).resolve().parent


def needles(platform):
    out = []
    for l in (here / "forbidden.tsv").read_text().splitlines():
        if not l.strip() or l.startswith("#"): continue
        where, needle, what, at, only = (l.split("\t") + ["", "", ""])[:5]
        if where == "reviewed" and os.environ.get("VULTI_REVIEWED") != "yes": continue
        if where == "separate" and os.environ.get("REPLACES_RELEASED") == "yes": continue
        if where not in ("all", "reviewed", "separate") and platform not in where.split(","): continue
        b = needle.encode().decode("unicode_escape").encode("latin-1")
        out.append((needle, what, [b, b.decode("utf-8", "replace").encode("utf-16-le")], set(only.split(":")[0].replace(" ", "").split(",")) - {""}))
    return out


def version():
    v = dict(l.split("=", 1) for l in (here / "version").read_text().splitlines() if re.match(r"[A-Z]+=", l))
    return v["VERSION"], v["BUILD"]


class Look:
    def __init__(self, platform):
        self.platform = platform; self.needles, self.found, self.named, self.files, self.bytes, self.faults = needles(platform), {}, {}, 0, 0, []

    def data(self, name, b, depth=0):
        """Returns the needles in `b`. One that a package holds only because a file inside it does is told once, for that file."""
        self.files += 1; self.bytes += len(b)
        last = re.split(r"[/!]", name)[-1]
        here = {needle for needle, what, forms, only in self.needles if any(f in b for f in forms)}
        inside = self.open(name, b, depth) if depth <= 6 else set()
        for needle, what, forms, only in self.needles:
            if needle in here - inside: (self.named if last in only else self.found).setdefault(needle, (what, []))[1].append(name)
        return here | inside

    def open(self, name, b, depth): return self.opened(name, b, depth)

    def opened(self, name, b, depth):
        found = set()
        def data(n, d, dep): found.update(self.data(n, d, dep))
        try:
            if b[:4] == b"PK\x03\x04":
                with zipfile.ZipFile(io.BytesIO(b)) as z:
                    for i in z.infolist():
                        if not i.is_dir(): data(f"{name}!{i.filename}", z.read(i), depth + 1)
                    self.archive(name, z)
            elif b[:8] == b"!<arch>\n": self.ar(name, b, depth, data)
            elif b[:4] == b"\xed\xab\xee\xdb": self.rpm(name, b, depth, data)
            elif b[:2] == b"\x1f\x8b": data(name + "!gz", gzip.decompress(b), depth + 1)
            elif b[:6] == b"\xfd7zXZ\x00": data(name + "!xz", lzma.decompress(b), depth + 1)
            elif b[257:262] == b"ustar":
                with tarfile.open(fileobj=io.BytesIO(b)) as t:
                    for m in t:
                        if m.isfile(): data(f"{name}!{m.name}", t.extractfile(m).read(), depth + 1)
            elif b[:6] == b"070701": self.cpio(name, b, depth, data)
            else: self.streams(name, b, depth, data)
        except Exception as e:
            self.faults.append(f"{name}: could not be opened as what it says it is ({type(e).__name__}: {e})")
        return found

    def streams(self, name, b, depth, data):
        # What an installer or a words.pack keeps packed: zlib and raw-lzma streams inside a file.
        for m in re.finditer(rb"\x78[\x01\x5e\x9c\xda]", b):
            d = zlib.decompressobj()
            try: got = d.decompress(b[m.start():m.start() + (64 << 20)], 256 << 20)
            except zlib.error: continue
            if len(got) >= 1024: data(f"{name}!zlib@{m.start()}", got, depth + 1)

    def ar(self, name, b, depth, data):
        at = 8
        while at + 60 <= len(b):
            h = b[at:at + 60]; n = int(h[48:58]); member = h[:16].decode().strip().rstrip("/")
            data(f"{name}!{member}", b[at + 60:at + 60 + n], depth + 1); at += 60 + n + (n & 1)

    def cpio(self, name, b, depth, data):
        at = 0
        while b[at:at + 6] == b"070701":
            f = [int(b[at + 6 + 8 * i:at + 14 + 8 * i], 16) for i in range(13)]
            size, n = f[6], f[11]; p = b[at + 110:at + 110 + n - 1].decode("utf-8", "replace")
            start = (at + 110 + n + 3) & ~3
            if p == "TRAILER!!!": break
            if size: data(f"{name}!{p}", b[start:start + size], depth + 1)
            at = (start + size + 3) & ~3

    def rpm(self, name, b, depth, data):
        r = subprocess.run(["rpm2cpio"], input=b, capture_output=True)
        if r.returncode: raise OSError("rpm2cpio: " + r.stderr.decode()[:200])
        self.cpio(name + "!payload", r.stdout, depth + 1, data)
        q = subprocess.run(["rpm", "-qp", "--qf", "%{VERSION} %{RELEASE}\n", "--scripts", "/dev/stdin"], input=b, capture_output=True)
        data(name + "!header", q.stdout, depth + 1)
        v, n = version(); first = q.stdout.decode().splitlines()[:1]
        if first != [f"{v} {n}"]: self.faults.append(f"{name}: version {first} is not release/version's {v} {n}")

    def archive(self, name, z):
        names = z.namelist(); v, n = version()
        if "AndroidManifest.xml" in names or "base/manifest/AndroidManifest.xml" in names:
            said = None
            for tool in sorted(Path(os.environ.get("ANDROID_HOME", "/nonexistent")).glob("build-tools/*/aapt2")):
                if "AndroidManifest.xml" in names and Path(name.split("!")[0]).is_file() and "!" not in name:
                    said = subprocess.run([str(tool), "dump", "badging", name], capture_output=True, text=True).stdout
            if said is None:
                if "!" not in name and "AndroidManifest.xml" in names: self.faults.append(f"{name}: no aapt2 (ANDROID_HOME) to read its manifest with")
                return
            if "application-debuggable" in said: self.faults.append(f"{name}: can be debugged")
            if "testOnly='-1'" in said or "testOnly" in said.split("\n")[0]: self.faults.append(f"{name}: is marked a test's")
            m = re.search(r"versionCode='(\d+)' versionName='([^']*)'", said)
            if self.platform == "wear": n = str(1000000000 + int(n))     # as the released watch app counts
            if not m or (m[2], m[1]) != (v, n): self.faults.append(f"{name}: version {m and (m[2], m[1])} is not release/version's {(v, n)}")
        if "manifest.json" in names:
            import json
            j = json.loads(z.read("manifest.json"))
            if j.get("version") != f"{v}.{n}": self.faults.append(f"{name}: extension version {j.get('version')} is not {v}.{n}")

    def path(self, p):
        p = Path(p)
        if p.is_dir():
            for f in sorted(p.rglob("*")):
                if f.is_file() and not f.is_symlink(): self.data(str(f), f.read_bytes())
            for plist in sorted(p.rglob("Info.plist")): self.plist(plist)
        elif p.is_file():
            b = p.read_bytes(); self.data(str(p), b)
            if p.suffix == ".deb": self.deb(p)
        else: self.faults.append(f"{p}: is not there")

    def deb(self, p):
        v, n = version()
        said = subprocess.run(["dpkg-deb", "-f", str(p), "Version"], capture_output=True, text=True).stdout.strip()
        if said != f"{v}-{n}": self.faults.append(f"{p}: version {said} is not release/version's {v}-{n}")

    def plist(self, p):
        import plistlib
        try: d = plistlib.loads(p.read_bytes())
        except Exception: return
        v, n = version()
        if "CFBundleIdentifier" not in d: return
        if (d.get("CFBundleShortVersionString"), d.get("CFBundleVersion")) != (v, n):
            self.faults.append(f"{p}: version {d.get('CFBundleShortVersionString')} ({d.get('CFBundleVersion')}) is not release/version's {v} ({n})")


def main(a):
    must = 0
    if a[:1] == ["--must-find"]: must = int(a[1]); a = a[2:]
    if len(a) < 2: print(__doc__, file=sys.stderr); return 2
    look = Look(a[0])
    if not look.needles: print("check: no needles", file=sys.stderr); return 2
    for p in a[1:]: look.path(p)
    if not look.files: print("check: nothing to look at", file=sys.stderr); return 2
    for needle, (what, files) in sorted(look.found.items()):
        print(f"check: '{needle}' ({what}) in {len(files)} file(s): " + "; ".join(files[:3]) + (" ..." if len(files) > 3 else ""))
    for needle, (what, files) in sorted(look.named.items()):
        print(f"check: (the name alone, allowed) '{needle}' in " + "; ".join(files[:3]))
    for f in look.faults: print("check: " + f)
    print(f"check: {a[0]}: {look.files} files, {look.bytes} bytes, {len(look.needles)} needles: {len(look.found)} found, {len(look.faults)} other faults")
    if must: return 0 if len(look.found) >= must else 1
    return 1 if look.found or look.faults else 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
