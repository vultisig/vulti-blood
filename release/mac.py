"""What only a Mac app's own form can say, for release/check.py mac. Reads property lists, signatures and a disk image itself: no Mac is needed.

faults(APP, names, version)   an .app, as release/mac.sh leaves it (signed "-") or as release/mac-sign.sh does (by a team); or the folder sign/ beside it
image(BYTES, APPS)            a disk image against the .app that lies beside it"""
import plistlib, re, struct, zlib
from pathlib import Path

ADHOC, RUNTIME = 0x2, 0x10000
SANDBOX, GROUPS, CAMERA = "com.apple.security.app-sandbox", "com.apple.security.application-groups", "com.apple.security.device.camera"
APP_ID, TEAM_ID, KEYS, FILL = "com.apple.application-identifier", "com.apple.developer.team-identifier", "keychain-access-groups", "com.apple.developer.authentication-services.autofill-credential-provider"


def entitlements(n, whole):
    """What each program may ask for and nothing else. The order of the key groups too: new items without a named one go into the first (bundle.sh says which has which). Without a profile (whole=False) what only one allows is not in the signature."""
    t, group = n["TEAM"], f"{n['TEAM']}.{n['SHARED']}"
    def by(ident, keys): return {APP_ID: f"{t}.{ident}", TEAM_ID: t, KEYS: keys, FILL: True} if whole else {}
    boxed = {SANDBOX: True, GROUPS: [group]}
    return {"VultiApp": {CAMERA: True, **({GROUPS: [group]} if whole else {}), **by(n["ID"], [group] if n["KEYS"] != n["ID"] else [f"{t}.{n['ID']}", group])}, "VultiSafari": boxed, "VultiAutoFill": {**boxed, **by(n["ID"] + ".autofill", [group])}}


def programs(n):
    """path: (identifier, whose entitlements). Every program of the bundle is here."""
    return {"Contents/MacOS/vulti-blood": (n["ID"], "VultiApp"), "Contents/MacOS/vulti-mcp": ("org.vulti.blood.mcp", None), "Contents/MacOS/vulti-native-host": ("org.vulti.blood.native-host", None),
            "Contents/Frameworks/libvulti_blood.dylib": (n["ID"] + ".vulti-blood", None), "Contents/PlugIns/VultiSafari.appex/Contents/MacOS/VultiSafari": (n["SAFARI"], "VultiSafari"),
            "Contents/PlugIns/VultiAutoFill.appex/Contents/MacOS/VultiAutoFill": (n["ID"] + ".autofill", "VultiAutoFill")}


def signature(b):
    """(identifier, team or "", flags, entitlements) of one program for one processor."""
    if b[:4] != b"\xcf\xfa\xed\xfe": raise ValueError("is not a program for one 64-bit processor")
    if struct.unpack_from("<I", b, 4)[0] != 0x0100000C: raise ValueError("is not for arm64")
    at = 32; sig = None
    for _ in range(struct.unpack_from("<I", b, 16)[0]):
        cmd, size = struct.unpack_from("<II", b, at)
        if cmd == 0x1D: sig = struct.unpack_from("<II", b, at + 8)
        at += size
    if sig is None: raise ValueError("is not signed")
    s = b[sig[0]:sig[0] + sig[1]]; magic, _, count = struct.unpack_from(">III", s)
    if magic != 0xFADE0CC0: raise ValueError("has a signature this cannot read")
    parts = dict(struct.unpack_from(">II", s, 12 + 8 * i) for i in range(count)); cd = s[parts[0]:]
    magic, _, ver, flags, _, ident = struct.unpack_from(">IIIIII", cd)
    if magic != 0xFADE0C02: raise ValueError("has a signature this cannot read")
    text = lambda o: cd[o:cd.index(b"\0", o)].decode()
    team = struct.unpack_from(">I", cd, 48)[0] if ver >= 0x20200 else 0
    ents = {}
    if 5 in parts:
        o = parts[5]; magic, size = struct.unpack_from(">II", s, o)
        if magic != 0xFADE7171: raise ValueError("has entitlements this cannot read")
        ents = plistlib.loads(s[o + 8:o + size]) if size > 8 else {}
    return text(ident), text(team) if team else "", flags, ents


def differ(have, want):
    return "; ".join([f"has {k} = {have[k]!r}" + (f", not {want[k]!r}" if k in want else ", which it may not") for k in have if have[k] != want.get(k)] + [f"lacks {k}" for k in want if k not in have])


def profile(b):
    """A provisioning profile: a property list with a signature round it."""
    a, z = b.index(b"<?xml"), b.index(b"</plist>") + 8
    return plistlib.loads(b[a:z])


def faults(p, n, version):
    p = Path(p); bad = []
    def say(what): bad.append(f"{p}: {what}")
    if p.name == "sign":
        for k, want in entitlements(n, True).items():
            f = p / f"{k}.entitlements"
            if not f.is_file(): say(f"{f.name} is not there"); continue
            d = differ(plistlib.loads(f.read_bytes()), want)
            if d: say(f"{f.name}: {d}")
        return bad
    if p.suffix != ".app": return [f"{p}: is neither an .app nor its sign/"]
    if p.name != n["NAME"] + ".app": say(f"it is not called {n['NAME']}.app")
    # Every program is known, and each is signed as it has to be: the hardened runtime, its own identifier, one team, and no more asked for than it may.
    there = {f.relative_to(p).as_posix(): f.read_bytes() for f in p.rglob("*") if f.is_file() and not f.is_symlink() and f.open("rb").read(4) in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf")}
    want = programs(n); teams = set()
    for x in sorted(set(there) - set(want)): say(f"{x} is a program nobody knows of")
    for x in sorted(set(want) - set(there)): say(f"{x} is not there")
    read = {}
    for x in sorted(set(want) & set(there)):
        try: read[x] = signature(there[x])
        except (ValueError, KeyError, struct.error) as e: say(f"{x} {e if isinstance(e, ValueError) else 'has a signature this cannot read'}"); continue
        teams.add(read[x][1])
        # The name of whoever built it, by the folder it was built in.
        for m in sorted(set(re.findall(rb"/Users/(?!Shared/)[A-Za-z0-9._-]+/", there[x]))): say(f"{x} names a person's folder of the Mac that built it")
    if len(teams) > 1: say(f"its programs are signed by {len(teams)} teams: {sorted(teams)}")
    signed = teams == {n["TEAM"]}
    if teams and not signed and teams != {""}: say(f"its team is {sorted(teams)}, not {n['TEAM']}")
    may = entitlements(n, signed)
    for x, (ident, team, flags, ents) in read.items():
        who = want[x]
        if ident != who[0]: say(f"{x} is signed as {ident}, not {who[0]}")
        if not flags & RUNTIME: say(f"{x} has not the hardened runtime")
        if bool(flags & ADHOC) == bool(team): say(f"{x} is signed by {team or 'nobody'}, and its flags say otherwise")
        d = differ(ents, may[who[1]] if who[1] else {})
        if d: say(f"{x} {d}")
    # The profiles: none as it is built, one for each of the two that need one once it is signed.
    for x, ident in (("Contents", n["ID"]), ("Contents/PlugIns/VultiAutoFill.appex/Contents", n["ID"] + ".autofill")):
        f = p / x / "embedded.provisionprofile"
        if f.is_file() != signed: say(f"{x}: a profile is {'there' if f.is_file() else 'not there'}, and the team is {sorted(teams)}"); continue
        if not signed: continue
        try: e = profile(f.read_bytes())["Entitlements"]
        except Exception: say(f"{f.relative_to(p)} cannot be read"); continue
        if e.get(APP_ID) != f"{n['TEAM']}.{ident}": say(f"{f.relative_to(p)} is for {e.get(APP_ID)}")
    for f in p.rglob("embedded.provisionprofile"):
        if f.relative_to(p).as_posix() not in ("Contents/embedded.provisionprofile", "Contents/PlugIns/VultiAutoFill.appex/Contents/embedded.provisionprofile"): say(f"{f.relative_to(p)}: a profile that nobody asked for")
    # What the property lists say.
    group = f"{n['TEAM']}.{n['SHARED']}"
    for x, ident in (("Contents", n["ID"]), ("Contents/PlugIns/VultiSafari.appex/Contents", n["SAFARI"]), ("Contents/PlugIns/VultiAutoFill.appex/Contents", n["ID"] + ".autofill")):
        try: d = plistlib.loads((p / x / "Info.plist").read_bytes())
        except Exception: say(f"{x}/Info.plist cannot be read"); continue
        for k, v in (("CFBundleIdentifier", ident), ("CFBundleDisplayName", n["NAME"]), ("CFBundleShortVersionString", version[0]), ("CFBundleVersion", version[1]), ("VultiAppGroup", group), ("VultiSharedKeychainGroup", group)):
            if d.get(k) != v: say(f"{x}/Info.plist: {k} is {d.get(k)!r}, not {v!r}")
        if x != "Contents": continue
        if d.get("NSBonjourServices") != [n["SERVICE"], "_vulti-check._tcp"]: say(f"it may look for {d.get('NSBonjourServices')} on the network")
        if d.get("VultiCapture") != n["CAPTURE"]: say(f"VultiCapture is {d.get('VultiCapture')!r}, not {n['CAPTURE']!r}")
        for k in d:
            if k in ("NSAppTransportSecurity", "LSEnvironment", "SUFeedURL"): say(f"Info.plist has {k}")
        schemes = [s for t in d.get("CFBundleURLTypes", []) for s in t.get("CFBundleURLSchemes", [])]; scratch = n["NAME"] == "Vulti Upgrade Test"
        if schemes != ([] if scratch else ["otpauth"]): say(f"it takes the links {schemes}")
    if not (p / "Contents/Resources/Notices/THIRD-PARTY-NOTICES.md").is_file(): say("has no THIRD-PARTY-NOTICES.md in it")
    return bad


def image(b, apps):
    """A disk image (UDIF: a last block of 512 bytes, "koly", and a property list of its blocks), made whole here and not mounted: mounting would show macOS the app
    in it. (what is wrong, all of it that is not one of the app's files): each file of an .app given beside it has to lie in it byte for byte, and was looked at there."""
    u64, u32 = (lambda d, o: int.from_bytes(d[o:o + 8], "big")), (lambda d, o: int.from_bytes(d[o:o + 4], "big"))
    koly = b[-512:]; fork = u64(koly, 24); xml = b[u64(koly, 216):u64(koly, 216) + u64(koly, 224)]; raw = {}; bad = []
    for part in plistlib.loads(xml)["resource-fork"]["blkx"]:
        d = part["Data"]; first, base = u64(d, 8), u64(d, 24)
        for i in range(u32(d, 200)):
            o = 204 + 40 * i; kind, start, count, at, n = u32(d, o), u64(d, o + 8), u64(d, o + 16), u64(d, o + 24), u64(d, o + 32)
            if kind in (0, 2, 0x7FFFFFFE, 0xFFFFFFFF) or not count: continue
            got = b[fork + base + at:fork + base + at + n]
            if kind == 0x80000005: got = zlib.decompress(got)
            elif kind != 1: raise OSError(f"a block of kind {kind:#x}, which is not zlib")
            if len(got) != 512 * count: raise OSError("a block is not as long as it says")
            raw[512 * (first + start)] = got
    whole = bytearray(max(o + len(g) for o, g in raw.items()))
    for o, g in raw.items(): whole[o:o + len(g)] = g
    for app in apps:
        for f in sorted((f for f in app.rglob("*") if f.is_file() and not f.is_symlink()), key=lambda f: -f.stat().st_size):
            d = f.read_bytes()
            if len(d) < 64: continue
            at = whole.find(d)
            if at < 0: bad.append(f"{f} is not in it as it is beside it")
            else: whole[at:at + len(d)] = bytes(len(d))
    return bad, bytes(whole)
