#!/usr/bin/env python3
"""release_check.py [WORK]      does release/check.py's kind `mac` see what it should? No Mac is needed: bundle.sh --no-sign lays the app as a release build in each of
the three name sets, round programs made here (a header, a few words, a signature of the form Apple's is); each broken copy of it has to be refused."""
import os, plistlib, shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path
root = Path(__file__).resolve().parents[2]; w = Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()); w.mkdir(exist_ok=True); bad = n_ok = 0
sys.dont_write_bytecode = True; sys.path.insert(0, str(root / "release")); import mac
base = {k: v for k, v in os.environ.items() if k not in ("VB_TRIAL", "VB_DRY_RUN", "REPLACES_RELEASED", "VB_OVER_INSTALLED", "VULTI_TEAM", "VB_FOR", "VULTI_REVIEWED", "VB_REHEARSAL", "VB_RELEASE")} | {"VB_KIND": "release", "VB_GATE": "1", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-", "PYTHONDONTWRITEBYTECODE": "1"}
SETS = {"Vulti Blood": {"VULTI_TEAM": "AB12345678"}, "Vulti Upgrade Test": {"VB_TRIAL": "upgrade", "VB_DRY_RUN": "yes", "VULTI_TEAM": "243DQ8379V"},
        "Vulti": {"REPLACES_RELEASED": "yes", "VULTI_TEAM": "5BP27CHH4Y", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host"}}
version = dict(l.split("=", 1) for l in (root / "release/version").read_text().splitlines() if l[:1].isalpha())


capture = next(l[8:] for l in (root / "release/capture").read_text().splitlines() if l.startswith("CAPTURE="))


def ok(what, good, said=""):
    global bad, n_ok
    n_ok += good; bad += not good
    if not good: print("WRONG", what, said[-600:], flush=True)


def program(ident, team="", flags=0x10000, ents=None, text=b"", cpu=0x0100000C):
    """A program with a signature: what release/mac.py reads of one."""
    head = struct.pack(">II", 0xFADE0C02, 0); name = ident.encode() + b"\0"; t = team.encode() + b"\0" if team else b""
    if not team: flags |= 2
    at = 52; cd = struct.pack(">IIIIIIIIIBBBBIII", 0xFADE0C02, at + len(name) + len(t), 0x20400, flags, 0, at, 0, 0, 0, 32, 2, 0, 12, 0, 0, at + len(name) if team else 0) + name + t
    parts = [(0, cd)]
    if ents is not None: x = plistlib.dumps(ents); parts.append((5, struct.pack(">II", 0xFADE7171, 8 + len(x)) + x))
    o = 12 + 8 * len(parts); idx = body = b""
    for k, p in parts: idx += struct.pack(">II", k, o + len(body)); body += p
    sig = struct.pack(">III", 0xFADE0CC0, o + len(body), len(parts)) + idx + body
    off = 48 + len(text); return struct.pack("<IIIIIIII", 0xFEEDFACF, cpu, 0, 2, 1, 16, 0, 0) + struct.pack("<IIII", 0x1D, 16, off, len(sig)) + text + sig


def run(env, *a): return subprocess.run(list(map(str, a)), capture_output=True, text=True, env=base | env, cwd=root)
def check(env, *a): r = run(env, sys.executable, "release/check.py", "mac", *a); return r.returncode, r.stdout + r.stderr
def image(app, spoil=None):
    """A disk image of zlib blocks with the app's files in it, one behind the other."""
    b = b"".join(f.read_bytes() for f in sorted(app.rglob("*")) if f.is_file()); b = b"HFS" + b.replace(*spoil) if spoil else b"HFS" + b
    b += bytes(-len(b) % 512); data = b""; runs = b""; k = 0; most = 1 << 20
    for i in range(0, len(b), most):
        z = zlib.compress(b[i:i + most]); c = len(b[i:i + most]) // 512; runs += struct.pack(">IIQQQQ", 0x80000005, 0, i // 512, c, len(data), len(z)); data += z; k += 1
    runs += struct.pack(">IIQQQQ", 0xFFFFFFFF, 0, len(b) // 512, 0, len(data), 0)
    blk = b"mish" + struct.pack(">IQQQ", 1, 0, len(b) // 512, 0) + bytes(200 - 32) + struct.pack(">I", k + 1) + runs
    xml = plistlib.dumps({"resource-fork": {"blkx": [{"Data": blk}]}})
    koly = bytearray(512); koly[:4] = b"koly"; koly[216:232] = struct.pack(">QQ", len(data), len(xml)); return data + xml + koly


def change(plist, **k):
    d = plistlib.loads(plist.read_bytes())
    for a, b in k.items():
        if b is None: d.pop(a, None)
        else: d[a] = b
    plist.write_bytes(plistlib.dumps(d))


for name, env in SETS.items():
    n = dict(l.split("=", 1) for l in run(env, sys.executable, "release/names.py", "--all").stdout.splitlines()); d = w / name.replace(" ", "-"); d.mkdir()
    for k in ("TEAM", "CAPTURE"): n[k] = run(env, sys.executable, "release/names.py", "--say", k).stdout.strip()
    ok(f"{name}: its names", n.get("NAME") == name and n["TEAM"] == env["VULTI_TEAM"] and n["CAPTURE"] == capture, str(n))
    words = "\n".join(n[k] for k in ("NAME", "ID", "SHARED", "KEYS", "SERVICE", "SAFARI", "HOST")).encode() + b"org.vulti.blood.native-host\0org.vulti.blood.mcp\0" + b"\n/Library/Application Support/" + name.encode() + b"\0"
    def lay(to, team):
        """The six programs, signed by nobody or by a team, into an app."""
        e = mac.entitlements(n, bool(team))
        for path, (ident, who) in mac.programs(n).items(): (to / path).parent.mkdir(parents=True, exist_ok=True); (to / path).write_bytes(program(ident, team, ents=e[who] if who else None, text=words))
    p = d / "parts"; stage = d / "stage"; lay(stage, "")
    for x in ("VultiSafari", "VultiAutoFill"):
        shutil.copytree(stage / f"Contents/PlugIns/{x}.appex", p / f"{x}.appex")
        ident = n["SAFARI"] if x == "VultiSafari" else n["ID"] + ".autofill"
        (p / f"{x}.appex/Contents/Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": ident, "CFBundleDisplayName": name, "CFBundleShortVersionString": version["VERSION"], "CFBundleVersion": version["BUILD"], "VultiAppGroup": f"{n['TEAM']}.{n['SHARED']}", "VultiSharedKeychainGroup": f"{n['TEAM']}.{n['SHARED']}"}))
    r = run(env, sys.executable, "mac/ui-shell/extension/own.py", "make", "blood/ext/browser", p / "VultiSafari.appex/Contents/Resources"); ok(f"{name}: the extension", r.returncode == 0, r.stderr)
    links = [] if name == "Vulti Upgrade Test" else ["--links"]; m = stage / "Contents/MacOS"; (d / "sign").mkdir()
    lab = ["--screens", *links, "--exe", m / "vulti-blood", "--library", stage / "Contents/Frameworks/libvulti_blood.dylib", "--helper", m / "vulti-mcp", "--helper", m / "vulti-native-host", "--plugin", p / "VultiSafari.appex", "--plugin", p / "VultiAutoFill.appex", "--no-sign"]
    r = run(env, "sh", "mac/ui-shell/bundle.sh", *lab, "--entitlements", d / "sign/VultiApp.entitlements", "--out", d / "out"); ok(f"{name}: bundle.sh", r.returncode == 0, r.stdout + r.stderr)
    for x in ("VultiSafari", "VultiAutoFill"): (d / f"sign/{x}.entitlements").write_bytes(plistlib.dumps(mac.entitlements(n, True)[x]))
    good = d / f"out/{name}.app"
    # The icons that Xcode's compiler makes on a Mac: the red ones; the gold, of the build in the released app's place and of its dry run, is a picture, and bundle.sh has laid it.
    for x in ("", "PlugIns/VultiSafari.appex/Contents/", "PlugIns/VultiAutoFill.appex/Contents/"):
        at = good / "Contents" / x / "Resources/AppIcon.icns"; at.parent.mkdir(parents=True, exist_ok=True)
        if name == "Vulti Blood": shutil.copyfile(root / "mac/ui-shell/LabRed.icns", at)
        elif x: shutil.copyfile(root / "release/gold/mac/ui-shell/LabRed.icns", at)
    ok(f"{name}: bundle.sh lays the gold icon itself", name == "Vulti Blood" or (good / "Contents/Resources/AppIcon.icns").is_file())
    c, said = check(env, good, d / "sign"); ok(f"{name}: as it is built, with the entitlements beside it (bundle.sh's own for the app)", c == 0, said)
    # As release/mac-sign.sh leaves it.
    signed = d / f"signed/{name}.app"; shutil.copytree(good, signed); lay(signed, n["TEAM"])
    def prof(ident): return b"0\x80" + plistlib.dumps({"Entitlements": {mac.APP_ID: f"{n['TEAM']}.{ident}", "get-task-allow": True}}) + b"tail"
    (signed / "Contents/embedded.provisionprofile").write_bytes(prof(n["ID"])); (signed / "Contents/PlugIns/VultiAutoFill.appex/Contents/embedded.provisionprofile").write_bytes(prof(n["ID"] + ".autofill"))
    c, said = check(env, signed); ok(f"{name}: signed by its team", c == 0, said)
    img = d / f"{name}-local.dmg"; img.write_bytes(image(signed)); c, said = check(env, signed, img); ok(f"{name}: and in a disk image", c == 0, said)
    img.write_bytes(image(signed, (b"libvulti", b"libwulti"))); c, said = check(env, signed, img); img.write_bytes(image(signed, (words[:20], words[:19] + b"!"))); c2, said2 = check(env, signed, img); ok(f"{name}: an image with another program is seen", c2 == 1 and "as it is beside it" in said2, said2)
    # Another set's environment does not pass it.
    for other, e2 in SETS.items():
        if other != name: c, said = check(e2, good); ok(f"{name} is not taken for {other}", c == 1, said)
    AP, FI, SA = "Contents/MacOS/vulti-blood", "Contents/PlugIns/VultiAutoFill.appex/Contents/MacOS/VultiAutoFill", "Contents/Info.plist"
    whole = mac.entitlements(n, True); t = n["TEAM"]
    def wr(path, b): return lambda a: ((a / path).parent.mkdir(parents=True, exist_ok=True), (a / path).write_bytes(b))
    broken = {
        "a program that may be debugged": (signed, wr(AP, program(n["ID"], t, ents=whole["VultiApp"] | {"com.apple.security.get-task-allow": True}, text=words)), "get-task-allow"),
        "a program that loads anybody's library": (signed, wr(AP, program(n["ID"], t, ents=whole["VultiApp"] | {"com.apple.security.cs.disable-library-validation": True}, text=words)), "which it may not"),
        "without the hardened runtime": (signed, wr(AP, program(n["ID"], t, 0, whole["VultiApp"], words)), "hardened runtime"),
        "a helper with entitlements": (signed, wr("Contents/MacOS/vulti-mcp", program("org.vulti.blood.mcp", t, ents={mac.CAMERA: True}, text=words)), "which it may not"),
        "a helper under another identifier": (signed, wr("Contents/MacOS/vulti-mcp", program("org.vulti.blood.other", t, text=words)), "is signed as"),
        "AutoFill without its group": (signed, wr(FI, program(n["ID"] + ".autofill", t, ents={k: v for k, v in whole["VultiAutoFill"].items() if k != mac.KEYS}, text=words)), "lacks"),
        "the group of another team": (signed, wr(AP, program(n["ID"], t, ents=whole["VultiApp"] | {mac.GROUPS: ["ZZ00000000." + n["SHARED"]]}, text=words)), mac.GROUPS),
        "one program by another team": (signed, wr(FI, program(n["ID"] + ".autofill", "ZZ00000000", ents=whole["VultiAutoFill"], text=words)), "2 teams"),
        "a program for another processor": (signed, wr(AP, program(n["ID"], t, ents=whole["VultiApp"], text=words, cpu=0x01000007)), "arm64"),
        "not signed at all": (signed, wr(AP, struct.pack("<IIIIIIII", 0xFEEDFACF, 0x0100000C, 0, 2, 0, 0, 0, 0) + words), "is not signed"),
        "a program nobody knows": (signed, wr("Contents/MacOS/more", program("more", t)), "nobody knows"),
        "no AutoFill": (good, lambda a: shutil.rmtree(a / "Contents/PlugIns/VultiAutoFill.appex"), "is not there"),
        "a signed one without its profile": (signed, lambda a: (a / "Contents/embedded.provisionprofile").unlink(), "a profile is not there"),
        "another app's profile": (signed, wr("Contents/embedded.provisionprofile", prof("org.other")), "is for"),
        "a profile in one that nobody signed": (good, wr("Contents/embedded.provisionprofile", prof(n["ID"])), "a profile is there"),
        "another version": (good, lambda a: change(a / SA, CFBundleVersion="1"), "CFBundleVersion"),
        "AutoFill of another version": (good, lambda a: change(a / "Contents/PlugIns/VultiAutoFill.appex/Contents/Info.plist", CFBundleShortVersionString="26.1"), "CFBundleShortVersionString"),
        "another identifier": (good, lambda a: change(a / SA, CFBundleIdentifier=n["ID"] + "x"), "CFBundleIdentifier"),
        "no group": (good, lambda a: change(a / SA, VultiAppGroup=None), "VultiAppGroup"),
        "the tests' service": (good, lambda a: change(a / SA, NSBonjourServices=[n["SERVICE"], "_vbuitest._tcp"]), "_vbuitest"),
        "captures the other way": (good, lambda a: change(a / SA, VultiCapture="blocked" if n["CAPTURE"] == "allowed" else "allowed"), "VultiCapture"),
        "setup links the other way": (good, lambda a: change(a / SA, CFBundleURLTypes=[] if links else [{"CFBundleURLSchemes": ["otpauth"]}]), "links"),
        "open transport": (good, lambda a: change(a / SA, NSAppTransportSecurity={"NSAllowsArbitraryLoads": True}), "NSAppTransportSecurity"),
        "no notices": (good, lambda a: shutil.rmtree(a / "Contents/Resources/Notices"), "THIRD-PARTY-NOTICES.md"),
        "the tests' driver": (good, wr(AP, program(n["ID"], text=words + b"walk FOLDER SCRIPT", ents=mac.entitlements(n, False)["VultiApp"])), "walk FOLDER"),
        "the other look's icon": (signed, lambda a: shutil.copyfile(root / ("release/gold" if name == "Vulti Blood" else "") / "mac/ui-shell/LabRed.icns", a / "Contents/Resources/AppIcon.icns"), "set's, not"),
        "no icon for AutoFill": (good, lambda a: (a / "Contents/PlugIns/VultiAutoFill.appex/Contents/Resources/AppIcon.icns").unlink(), "icons found"),
        "the builder's name": (good, wr(AP, program(n["ID"], text=words + b"/Users/somebody/src/a.c", ents=mac.entitlements(n, False)["VultiApp"])), "person's folder"),
        "the direct way": (good, wr(AP, program(n["ID"], text=words + b"iroh may go directly", ents=mac.entitlements(n, False)["VultiApp"])), "iroh may go"),
    }
    if name != "Vulti": broken["the released app's host"] = (good, wr(AP, program(n["ID"], text=words + b'"com.vulti.host"', ents=mac.entitlements(n, False)["VultiApp"])), "com.vulti.host")
    keys = whole["VultiApp"][mac.KEYS]; own, shared = f"{t}.{n['ID']}", f"{t}.{n['SHARED']}"
    ok(f"{name}: the key groups", keys == ([own, shared] if name == "Vulti Blood" else [shared]), str(keys))
    for what, other in (("the key groups the other way round", [shared, own] if name == "Vulti Blood" else [own, shared]), ("the key groups, one more", keys + [own + ".more"])):
        broken[what] = (signed, wr(AP, program(n["ID"], t, ents=whole["VultiApp"] | {mac.KEYS: other}, text=words)), mac.KEYS)
    if name == "Vulti":
        for what, where in (("the app", AP), ("the library", "Contents/Frameworks/libvulti_blood.dylib"), ("a helper", "Contents/MacOS/vulti-mcp"), ("AutoFill", FI)):
            who = mac.programs(n)[where]
            for more in (b"Vulti Blood", b"org.vulti.blood\0", b"org.vulti.blood.shared"): broken[f"{more.decode()!r} in {what}"] = (good, wr(where, program(who[0], ents=mac.entitlements(n, False)[who[1]] if who[1] else None, text=words + more)), more.decode()[:11])
        broken["Vulti Blood in the browsers' extension"] = (good, lambda a: (a / "Contents/PlugIns/VultiSafari.appex/Contents/Resources/popup.js").write_text("// Vulti Blood"), "Vulti Blood")
        broken["Vulti Blood in a property list"] = (good, lambda a: change(a / SA, NSCameraUsageDescription="Vulti Blood"), "Vulti Blood")
    if name != "Vulti Upgrade Test": broken["the rehearsal's name"] = (good, wr(AP, program(n["ID"], text=words + b"org.vulti.blood.upgrade", ents=mac.entitlements(n, False)["VultiApp"])), "upgrade")
    for what, (of, do, want) in broken.items():
        a = d / f"b/{name}.app"; shutil.rmtree(d / "b", ignore_errors=True); shutil.copytree(of, a); do(a); c, said = check(env, a)
        ok(f"{name}: {what}", c == 1 and want in said, said)
    s2 = d / "b2/sign"; shutil.copytree(d / "sign", s2); change(s2 / "VultiApp.entitlements", **{"com.apple.security.cs.allow-jit": True}); c, said = check(env, good, s2); ok(f"{name}: an entitlement more for the signer", c == 1 and "allow-jit" in said, said)
    # bundle.sh itself: what a release build may not be told.
    for what, more in (("another team", ["--team", "ZZ00000000"]), ("another version", ["--version", "1.0"]), ("the tests' driver", ["--driver"]), ("another name", ["--name", "Vulti Blood X"])):
        r = run(env, "sh", "mac/ui-shell/bundle.sh", *lab, *more, "--out", d / "no"); ok(f"{name}: bundle.sh takes {what}", r.returncode != 0, r.stdout)
    if name == "Vulti Upgrade Test": r = run(env, "sh", "mac/ui-shell/bundle.sh", "--links", *lab, "--out", d / "no"); ok("the dry run claims setup links", r.returncode != 0, r.stdout)
# The names' own rules.
say = lambda e, k="TEAM": run(e, sys.executable, "release/names.py", "--say", k)
place = SETS["Vulti"]
for what, e, want in (("no team", {}, "VULTI_TEAM is not set"), ("the lab's team for people", {"VULTI_TEAM": "243DQ8379V"}, "a lab's name"), ("the released app's place without a team", {k: v for k, v in place.items() if k != "VULTI_TEAM"}, "VULTI_TEAM is not set"),
                      ("the released app's place with another team", place | {"VULTI_TEAM": "AB12345678"}, "not the released app's team"), ("the released app's place with another host", place | {"VULTI_HOST_NAME": "com.vulti.blood.host"}, "are not the released app's"), ("a dry run with the released app's team", SETS["Vulti Upgrade Test"] | {"VULTI_TEAM": "5BP27CHH4Y"}, "not for a dry run"),
                      ("both at once", place | {"VB_TRIAL": "upgrade", "VB_DRY_RUN": "yes"}, "never with REPLACES_RELEASED"), ("a dry run for Linux", SETS["Vulti Upgrade Test"] | {"VB_FOR": "linux"}, "the Mac's alone")):
    r = say(e); ok(what, r.returncode != 0 and want in r.stderr, r.stdout + r.stderr)
r = say({k: v for k, v in place.items() if k != "REPLACES_RELEASED"}, "ID"); ok("the released app's names in the environment alone change nothing", r.stdout.strip() == "org.vulti.blood", r.stdout + r.stderr)
if len(sys.argv) < 2: shutil.rmtree(w)
print(f"release_check.py (mac): {n_ok} as they should be, {bad} not"); sys.exit(bad > 0)
