#!/usr/bin/env python3
"""release/check.py PLATFORM PATH...    is a built package fit to be a release?

Every file of every PATH is searched, packages inside packages too (zip, apk, aab, jar, deb, rpm, tar, gz, xz, an NSIS
installer's LZMA, a Mac's disk image, and zlib streams of 1 KiB or more), for each needle of release/forbidden.tsv that is for PLATFORM, as ASCII and as UTF-16LE.
Then what only the package's own form can say: an Android manifest that can be debugged or is a test's, a version that
is not release/version's or an application id that is a test build's (an APK through aapt2 of ANDROID_HOME, a bundle through VB_BUNDLETOOL), an Apple
bundle with get-task-allow, a Mac app's names, groups, programs, signatures and entitlements (mac.py), a look that is not the gold one (worn.py), the crash text in a program, a watch app's own names, slices, files and notices (watchos.py; PLATFORM watch, or watch-released
for 26.9's own carried by our iPhone app; PATH its .app or what holds it; VB_TRIAL=upgrade: the rehearsal's).

Exit 0: none found. 1: something found, each printed with the file it is in. 2: it could not look.
--must-find N: the other way round, for the check of this check: exit 0 only if at least N different needles ARE found
(a test build, which has them)."""
import gzip, io, lzma, os, re, subprocess, sys, tarfile, tempfile, zipfile, zlib
from pathlib import Path

here = Path(__file__).resolve().parent
sys.dont_write_bytecode = True; sys.path.insert(0, str(here)); import worn
DRY = os.environ.get("VB_DRY_RUN") == "yes"       # the Mac's dry run of the build in the released app's place (release/mac.sh)
NSIS = b"\xef\xbe\xad\xdeNullsoftInst"


def needles(platform):
    out = []
    for l in (here / "forbidden.tsv").read_text().splitlines():
        if not l.strip() or l.startswith("#"): continue
        where, needle, what, at, only = (l.split("\t") + ["", "", ""])[:5]
        if where == "reviewed" and os.environ.get("VULTI_REVIEWED") != "yes": continue
        if where == "separate" and os.environ.get("REPLACES_RELEASED") == "yes": continue
        if where == "place" and os.environ.get("REPLACES_RELEASED") != "yes": continue
        if DRY and (where == "scratch" or needle == os.environ.get("VULTI_TEAM")): continue      # the dry run's own names, and the team it was told
        if where == "scratch" and platform.startswith("watch") and os.environ.get("VB_TRIAL") == "upgrade": continue      # the rehearsal's watch app is looked at under its own names, and said so
        if where not in ("all", "reviewed", "separate", "scratch", "place") and platform not in where.split(","): continue
        b = needle.encode().decode("unicode_escape").encode("latin-1")
        out.append((needle, what, [b, b.decode("utf-8", "replace").encode("utf-16-le")], set(only.split(":")[0].replace(" ", "").split(",")) - {""}))
    return out


def version():
    v = dict(l.split("=", 1) for l in (here / "version").read_text().splitlines() if re.match(r"[A-Z]+=", l))
    return v["VERSION"], v["BUILD"]


CARRIED = {"mac": ("NAME", "ID", "SHARED", "KEYS", "SERVICE", "SAFARI", "HOST"), "ios": ("NAME", "PHONE_ID", "PHONE_KEYS", "PHONE_SHARED", "PHONE_GROUP"), "android": ("ID",), "windows": ("ID", "HOST"), "gate": ("NAME", "ID", "SHARED", "HOST")}


# What every build says of itself until the owner has said VULTI_REVIEWED=yes (checks/notices/parts.py, UNREAD; release/lib.sh, vb_reviewed).
UNREAD = b"No outside cryptographer has reviewed this app."
KEEPS = ("gate", "wear", "web")      # may have the crash text: the gate looks at the compiler's own text; the Wear app and the web app for 27.8 alone (release/wear.sh, wasm.sh say why)


class Look:
    def __init__(self, platform):
        self.names_seen, self.wanted = set(), []; self.worn = worn.Worn(platform)
        if platform in CARRIED:
            for key in CARRIED[platform]:
                r = subprocess.run([sys.executable, str(here / "names.py"), "--say", key], capture_output=True, text=True, env=dict(os.environ, VB_KIND="release"))
                if not r.returncode: self.wanted.append(r.stdout.strip())
        self.noticed, self.unread, self.tops, self.says = set(), set(), [], []; self.platform, self.needles, self.found, self.named, self.files, self.bytes, self.faults = platform, needles(platform), {}, {}, 0, 0, []

    def data(self, name, b, depth=0):
        """Returns the needles in `b`. One that a package holds only because a file inside it does is told once, for that file."""
        self.files += 1; self.bytes += len(b); self.worn.see(name, b)
        for v in self.wanted:
            if v.encode() in b or v.encode("utf-16-le") in b: self.names_seen.add(v)
        last = re.split(r"[/!]", name)[-1]
        # What a trap would say: file and line of every place that can trap. The apps say it nowhere, and it is a tenth of a program (decision 116): `--strip-blame`.
        if self.platform not in KEEPS and b"\0" in b[:4096] and (n := len(re.findall(rb"[a-z0-9_]\.blood:[0-9]", b))): self.faults.append(f"{name}: has the crash text, {n} places (VB_PACKAGED, release/lib.sh)")
        if last == "THIRD-PARTY-NOTICES.md" and len(b) > 1000:
            self.noticed.add(name.split("!")[0])
            if UNREAD in b: self.unread.add(name.split("!")[0])
        if name.endswith("/share/vulti-blood/version"): self.says.append((name, b.decode("utf-8", "replace").strip()))
        # How the two helpers are signed and known to the app's sockets in every build (release/mac.py): no name that a person meets. A program keeps its texts with nothing between them.
        if b"org.vulti.blood." in b and os.environ.get("REPLACES_RELEASED") == "yes": b = re.sub(rb"org\.vulti\.blood\.(?:mcp|native-host)", lambda m: bytes(len(m[0])), b)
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
            elif b[:2] == b"MZ" and NSIS in b: self.nsis(name, b, depth, data)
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

    def nsis(self, name, b, depth, data):
        """An NSIS installer: after the stub, a first header (flags, the mark, the header's and the data's lengths), then everything it installs. With
        `SetCompressor /SOLID lzma` that is one LZMA stream: 5 bytes of properties and the raw stream, with no length. In it lie the script's
        strings, each file whole, and the uninstaller's own header."""
        at = b.index(NSIS) + len(NSIS) + 8; props = b[at:at + 5]
        if props[0] != 0x5D or not 1 << 12 <= int.from_bytes(props[1:], "little") <= 1 << 30:
            # Not solid LZMA: zlib is found as anywhere else; what is neither is said, for then nothing was looked at.
            before = self.files; self.streams(name, b, depth, data)
            if self.files == before: self.faults.append(f"{name}: an NSIS installer this check cannot open (not solid LZMA, not zlib)")
            return
        d = lzma.LZMADecompressor(lzma.FORMAT_RAW, filters=[lzma._decode_filter_properties(lzma.FILTER_LZMA1, props)])
        got = d.decompress(b[at + 5:])
        if len(got) < 1 << 16: raise OSError(f"its LZMA stream gave {len(got)} bytes")
        # The stream: the header's length and the header, then each block of data behind its length. The header (Unicode, 32 bits): flags, eight
        # (offset, count) pairs for its blocks, of which the third is the script's entries (seven numbers each) and the fourth its strings. Entry 20
        # extracts a file: its second number is where the name stands among the strings, its third where the data stands among the blocks.
        u32 = lambda o: int.from_bytes(got[o:o + 4], "little")
        size = u32(0); head = got[4:4 + size]; h32 = lambda o: int.from_bytes(head[o:o + 4], "little")
        entries, count, strings = h32(4 + 16), h32(4 + 20), h32(4 + 24)
        def text(o):
            s = head[strings + 2 * o:]; end = next(i for i in range(0, len(s), 2) if s[i:i + 2] == b"\0\0")
            return s[:end].decode("utf-16-le", "replace")
        names = {h32(e + 12): text(h32(e + 8)) for e in range(entries, entries + 28 * count, 28) if h32(e) == 20}
        data(f"{name}!nsis/(script)", head, depth + 1)
        o = 4 + size
        while o + 4 <= len(got):
            n = u32(o)
            if n > len(got) - o - 4: raise OSError("a block of data is longer than what is left")
            data(f"{name}!nsis/{names.pop(o - 4 - size, f'(block at {o - 4 - size})')}", got[o + 4:o + 4 + n], depth + 1); o += 4 + n
        if names: raise OSError(f"{len(names)} files of the script have no data")
        self.version_resource(name, b[:at])

    def version_resource(self, name, b):
        """A Windows program's fixed file version is release/version's VERSION, and then noughts: 26.64.0.0."""
        v, _ = version(); want = ([int(x) for x in v.split(".")] + [0, 0])[:4]
        # The last one: windows/pkg/resources.py lays the app's own behind the one Blood's linker made, which stays in the file unused.
        at = b.rfind("VS_VERSION_INFO".encode("utf-16-le") + b"\0\0\0\0\xbd\x04\xef\xfe")
        if at < 0: self.faults.append(f"{name}: no version resource"); return
        ms, ls = int.from_bytes(b[at + 42:at + 46], "little"), int.from_bytes(b[at + 46:at + 50], "little")
        said = [ms >> 16, ms & 0xFFFF, ls >> 16, ls & 0xFFFF]
        if said != want: self.faults.append(f"{name}: version {'.'.join(map(str, said))} is not release/version's {'.'.join(map(str, want))}")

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
        v, _ = version(); first = q.stdout.decode().splitlines()[:1]
        if first != [f"{v} 1"]: self.faults.append(f"{name}: version {first} is not release/version's {v}, release 1")

    def archive(self, name, z):
        names = z.namelist(); v, n = version()
        top = "!" not in name and Path(name).is_file()
        if "AndroidManifest.xml" in names and top:
            said = None
            for tool in sorted(Path(os.environ.get("ANDROID_HOME", "/nonexistent")).glob("build-tools/*/aapt2")):
                said = subprocess.run([str(tool), "dump", "badging", name], capture_output=True, text=True).stdout
            if said is None: self.faults.append(f"{name}: no aapt2 (ANDROID_HOME) to read its manifest with"); return
            m = re.search(r"package: name='([^']*)' versionCode='(\d*)' versionName='([^']*)'", said)
            self.android(name, m and m[1], m and m[2], m and m[3], "application-debuggable" in said, "testOnly='-1'" in said or "testOnly" in said.split("\n")[0])
            tree = subprocess.run([str(tool), "dump", "xmltree", "--file", "AndroidManifest.xml", name], capture_output=True, text=True).stdout
            self.capture(name, re.findall(r'="com\.vulti\.blood\.capture" \(Raw:.*\n\s*A: \S*:value\(0x[0-9a-f]+\)="([^"]*)"', tree))
        if "base/manifest/AndroidManifest.xml" in names and top:
            # A bundle's manifest is a protocol buffer: bundletool reads it back as XML.
            tool = os.environ.get("VB_BUNDLETOOL", "")
            if not Path(tool).is_file(): self.faults.append(f"{name}: no bundletool (VB_BUNDLETOOL) to read its manifest with"); return
            said = subprocess.run(["java", "-jar", tool, "dump", "manifest", "--bundle", name], capture_output=True, text=True).stdout
            def of(attr): m = re.search(rf'\b{attr}="([^"]*)"', said); return m and m[1]
            self.android(name, of("package"), of("android:versionCode"), of("android:versionName"), of("android:debuggable") == "true", of("android:testOnly") == "true")
            self.capture(name, [m[1] for x in re.findall(r"<meta-data[^>]*>", said) if "com.vulti.blood.capture" in x and (m := re.search(r'android:value="([^"]*)"', x))])
        if "manifest.json" in names:
            import json
            j = json.loads(z.read("manifest.json"))
            if j.get("version") != v: self.faults.append(f"{name}: extension version {j.get('version')} is not {v}")

    def capture(self, name, said):
        """Whether the phone may picture the screens, as release/capture says for this build."""
        if self.platform != "android": return
        r = subprocess.run([sys.executable, str(here / "names.py"), "--say", "CAPTURE"], capture_output=True, text=True); want = r.stdout.strip() or r.stderr.strip()
        if said != [want]: self.faults.append(f"{name}: pictures of its screens are {' and '.join(said) or 'not spoken of'}, not {want}")

    def android(self, name, package, code, named, debuggable, test_only):
        v, n = version()
        if self.platform == "wear": n = str(1000000000 + int(n))     # as the released watch app counts
        if debuggable: self.faults.append(f"{name}: can be debugged")
        if test_only: self.faults.append(f"{name}: is marked a test's")
        if (named, code) != (v, n): self.faults.append(f"{name}: version {(named, code)} is not release/version's {(v, n)}")
        if package in (None, "com.vulti.blood") or re.search(r"preview|screens|\.lab\b|\.test\b", package): self.faults.append(f"{name}: its application id {package} is a test build's")

    def built_with(self, p):
        """BUILT-WITH, which release/build.sh writes beside the packages, against release/pins: the tools that make the machine code."""
        pins = dict(l.split("=", 1) for l in (here / "pins").read_text().splitlines() if re.match(r"[A-Z0-9_]+=", l))
        said = dict(l.split("=", 1) for l in p.read_text().splitlines() if "=" in l)
        v, n = version()
        if not said.get("version", "").startswith(f"{v} build={n} kind=release"): self.faults.append(f"{p}: it is of {said.get('version')}, not release/version's release build")
        if "blood" in said and said.get("host", "").startswith("Darwin"):
            # release/pins has neither a compiler's sum nor an LLVM for a Mac yet: version and vintage, and the std below.
            if not said["blood"].startswith(f"blood {pins['BLOOD']} ") or f"store vintage #{pins['BLOOD_VINTAGE']}" not in said["blood"]: self.faults.append(f"{p}: the compiler is not of the pin's version and vintage ({said['blood'][:80]})")
        elif "blood" in said:
            if pins["BLOOD_COMPILER_SHA256"] not in said["blood"]: self.faults.append(f"{p}: the compiler is not the pinned one ({said['blood'][:60]})")
            if pins["LIBLLVM_SHA256"] not in said.get("libllvm", ""): self.faults.append(f"{p}: libLLVM is not the pinned one ({said.get('libllvm', '')[:80]})")
            if said.get("release_cc") != "libllvm": self.faults.append(f"{p}: BLOOD_RELEASE_CC was {said.get('release_cc')}")
        if "blood" in said and not os.environ.get("VB_REHEARSAL") and said.get("std", "none") != "none":
            # The std's own files on every host; the store's name, which follows the compiler's binary too, where the pin is of that host.
            if said.get("std_sources") != pins["BLOOD_STD_SOURCES"]: self.faults.append(f"{p}: the std is not the pinned compiler's own ({said.get('std_sources', 'not said')[:40]})")
            elif said.get("host") == "Linux x86_64" and said["std"] != pins["BLOOD_STD_KEY"]: self.faults.append(f"{p}: another compiler than the pinned one built the std store ({said['std'][:40]})")
        # A program for the web or for a watch has the text's own mark nowhere, with the text and without it: what it was built with has to say so.
        if "blood" in said and said.get("crash_text") != ("in it" if self.platform in ("wear", "web") else "none"): self.faults.append(f"{p}: crash text: {said.get('crash_text', 'not said')} (release/lib.sh)")
        if "toolkit" in said and not os.environ.get("VB_REHEARSAL") and said["toolkit"] != pins["BLOOD_UI"]: self.faults.append(f"{p}: the toolkit is not the pinned one ({said['toolkit'][:50]})")
        # The C compilers, linkers and other tools the platform's script named (lib.sh vb_made_by): each one's bytes are some pin's.
        sums = {v for k, v in pins.items() if k.endswith("_SHA256")}
        for role in ("cc", "ld", "ar", "strip", "start_files"):
            m = re.search(r"sha256=([0-9a-f]{64})", said.get(role, ""))
            if m and m.group(1) not in sums: self.faults.append(f"{p}: {role} is no pinned tool ({said[role][:90]})")
        if os.environ.get("VB_REHEARSAL"): self.faults = [f for f in self.faults if not (str(p) in f and "the compiler is not the pinned one" in f)]

    def path(self, p):
        p = Path(p)
        if p.name == "BUILT-WITH" and p.is_file(): return self.built_with(p)
        if p.is_dir():
            for f in sorted(p.rglob("*")):
                if f.is_file() and not f.is_symlink(): self.data(str(f), f.read_bytes())
            for plist in sorted(p.rglob("Info.plist")): self.plist(plist)
            if self.platform in ("watch", "watch-released"): self.watch(p)
            if self.platform == "mac": import mac; self.faults += mac.faults(p, self.named_now(), version())
        elif p.is_file():
            b = p.read_bytes()
            if b[-512:-508] == b"koly":
                import mac
                try: bad, rest = mac.image(b, self.apps)
                except Exception as e: self.faults.append(f"{p}: could not be opened as a disk image ({type(e).__name__}: {e})")
                else:
                    self.faults += [f"{p}: {x}" for x in bad]; self.data(f"{p}!(what is not the app's files)", rest)
                    if self.apps and not bad: self.noticed.add(str(p))
            else: self.data(str(p), b)
            if p.suffix == ".deb": self.deb(p)
            if p.suffix == ".msi": self.msi(p)
            if self.platform == "windows" and b[:2] == b"MZ" and NSIS not in b and not p.name.startswith("vulti-"): self.version_resource(str(p), b)
        else: self.faults.append(f"{p}: is not there")

    def named_now(self):
        """The names this build has to have, from release/names.py."""
        n = {}
        for key in ("NAME", "ID", "SHARED", "SERVICE", "SAFARI", "TEAM", "CAPTURE", "KEYS"):
            r = subprocess.run([sys.executable, str(here / "names.py"), "--say", key], capture_output=True, text=True, env=dict(os.environ, VB_KIND="release"))
            if r.returncode: self.faults.append(f"names.py --say {key}: {r.stderr.strip()[:160]}")
            n[key] = r.stdout.strip()
        return n

    def watch(self, p):
        import watchos
        said = {}
        for k in ("PHONE_ID", "NAME"):
            r = subprocess.run([sys.executable, str(here / "names.py"), "--say", k], capture_output=True, text=True, env=dict(os.environ, VB_KIND="test" if os.environ.get("VB_TRIAL") == "upgrade" else "release"))
            if r.returncode: self.faults.append(f"names.py --say {k}: {r.stderr.strip()[:120]}"); return
            said[k] = r.stdout.strip()
        # The released one is as it was: it says nothing of others' work itself. Its iPhone app has licences-watch.txt for it (ios/lab/project.sh), and scripts/test-now/iphone-release.sh wants that.
        if self.platform == "watch-released": self.faults += watchos.faults(p, said["PHONE_ID"], {}, version(), said["NAME"], True); return
        with tempfile.TemporaryDirectory() as d:
            m = subprocess.run([sys.executable, str(here.parent / "checks/notices/parts.py"), "put", "watch", d], capture_output=True, text=True)
            if m.returncode: self.faults.append(f"parts.py put watch: {m.stderr.strip()[:120]}"); return
            self.faults += watchos.faults(p, said["PHONE_ID"], {f.name: f.read_bytes() for f in Path(d).iterdir()}, version(), said["NAME"])

    def deb(self, p):
        v, _ = version()
        said = subprocess.run(["dpkg-deb", "-f", str(p), "Version"], capture_output=True, text=True).stdout.strip()
        if said != v: self.faults.append(f"{p}: version {said} is not release/version's {v}")

    def msi(self, p):
        import tempfile
        sys.path.insert(0, str(here.parent / "windows/pkg"))
        from msi_version import inside
        v = inside(version()[0])
        said = [l.split("\t")[1].strip() for l in subprocess.run(["msiinfo", "export", str(p), "Property"], capture_output=True, text=True).stdout.splitlines() if l.startswith("ProductVersion\t")]
        if said != [v]: self.faults.append(f"{p}: version {said} is not release/version's {v}")
        with tempfile.TemporaryDirectory() as t:
            r = subprocess.run(["msiextract", "-C", t, str(p)], capture_output=True)
            held = sorted(f for f in Path(t).rglob("*") if f.is_file())
            if r.returncode or not held: self.faults.append(f"{p}: cannot be opened")
            # The picture that Windows' list of programs shows lies beside the files, in a stream of its own.
            self.worn.see(f"{p}!Icon/vulti.ico", subprocess.run(["msiinfo", "extract", str(p), "Icon.vulti.ico"], capture_output=True).stdout)
            for f in held: self.data(f"{p}!{f.name}", f.read_bytes())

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
    look.apps = [Path(p) for p in a[1:] if p.endswith(".app") and Path(p).is_dir()]
    if a[0].startswith("watch") and os.environ.get("VB_TRIAL") == "upgrade": print("check: THE REHEARSAL'S WATCH APP (VB_TRIAL=upgrade), for nobody but whoever tries it")
    if DRY: print("check: THE DRY RUN UNDER A SCRATCH NAME (VB_DRY_RUN=yes), for nobody but whoever tries it" + (f"; its own team {os.environ['VULTI_TEAM']} is not counted" if os.environ.get("VULTI_TEAM") else ""))
    for p in a[1:]: look.path(p)
    # A release build carries exactly the release names (blood/ui_app/core/own_name.blood; release/names.py): the app's id and the browsers' host must
    # be in what was built for a platform whose app has them compiled in. The trial names derived from them are marks (…screens…).
    # What the installed app is found by (release/installed): folder, key service, key group and app group, where the platform's program spells them.
    if not must and a[0] in CARRIED:
        for key in CARRIED[a[0]]:
            said = subprocess.run([sys.executable, str(here / "names.py"), "--say", key], capture_output=True, text=True, env=dict(os.environ, VB_KIND="release"))
            if said.returncode: look.faults.append(f"names.py --say {key}: {said.stderr.strip()[:120]}"); continue
            # Android's id comes from the environment (VULTI_ANDROID_ID, android/ui_shell/apk.sh): another one is another app to Android. Said, not refused.
            asked = os.environ.get("VULTI_ANDROID_ID", "")
            if a[0] == "android" and asked and asked != said.stdout.strip():
                print(f"check: THE PACKAGE WAS ASKED FOR AS {asked}, NOT THE INSTALLED APP'S {said.stdout.strip()}: to Android it is another app, with no vault and no keys of that one"); continue
            if said.stdout.strip() not in look.names_seen: look.faults.append(f"the release name {key} = {said.stdout.strip()} is in nothing that was built")
    # A build is called YY.BUILD and nothing else (decision 103): the number the systems count by stands in no file's name, nor in what the Linux app says of itself.
    if not must and a[0] != "gate":
        v, n = version()
        for p in a[1:]:
            for f in [Path(p), *(sorted(Path(p).rglob("*")) if Path(p).is_dir() else [])]:
                if re.search(rf"(?<![0-9A-Za-z]){n}(?![0-9A-Za-z])", f.name): look.faults.append(f"{f}: its name holds {n}, which is for the systems; people call it {v}")
    for name, said in look.says:
        if said != version()[0]: look.faults.append(f"{name}: the app would say {said!r}, not {version()[0]}")
    # The gold look (worn.py). A lone program or a folder of work is no package.
    if not must: look.faults += look.worn.faults([p for p in a[1:] if p.endswith((".deb", ".rpm", "setup.exe", ".msi", ".apk", ".aab", ".zip", ".xpi", ".app"))])
    # Every package carries the notices of what it is made from. A lone program or a folder of work is no package.
    if not must and a[0] != "gate":
        for p in a[1:]:
            if Path(p).is_file() and (Path(p).suffix if not p.endswith(".tar.gz") else ".deb") in (".deb", ".rpm", ".exe", ".msi", ".apk", ".aab", ".zip", ".xpi", ".dmg") and str(p) not in look.noticed and Path(p).name not in ("vulti.exe", "vulti-mcp.exe", "vulti-native-host.exe"):
                look.faults.append(f"{p}: has no THIRD-PARTY-NOTICES.md in it")
    # In the released app's place nothing says any more that an app is for test vaults (forbidden.tsv, `place`): so what is true of it has to be there instead. 26.9's own watch app
    # is as it was, and an extension or a helper alone is no app.
    if not must and os.environ.get("REPLACES_RELEASED") == "yes" and os.environ.get("VULTI_REVIEWED") != "yes" and a[0] not in ("gate", "watch-released", "ext"):
        for p in a[1:]:
            # A disk image holds the app beside it byte for byte (mac.image); a folder of entitlements holds no app.
            of = lambda all_: str(p) in all_ or any(u.startswith(str(p) + "/") for u in all_)
            if p.endswith(".dmg") or not (of(look.noticed) or p.endswith(".app")): continue
            if not of(look.unread): look.faults.append(f"{p}: does not say: {UNREAD.decode()}")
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
