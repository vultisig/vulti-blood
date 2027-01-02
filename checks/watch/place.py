#!/usr/bin/env python3
"""place.py VULTI     scripts/test-now/iphone-release.sh from its first line to its last without a Mac. VULTI: a clone of vultisig/vulti with v26.9, only read.

On the PATH: XcodeGen 2.49.0, git, Python. The project is the real one, without its libraries (VB_PROJECT_ONLY); what Apple's tools do is done by stand-ins, which make the
app out of that very project: its plists, its entitlements, its names, and a program of two slices with the key service that the watch's source names. So it says what the
script makes, asks and refuses, and nothing of Xcode, of a real signature or of a watch. The checkout has to be committed: the script wants a clean one.
It runs with the rehearsal's names and with the released app's; then with one thing wrong at a time, and each has to be refused for its reason."""
import json, os, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; vulti = Path(sys.argv[1]).resolve()
d = Path(tempfile.mkdtemp(prefix="place.", dir=os.environ.get("TMPDIR"))); W, B = d / "w", d / "bin"; B.mkdir()
pin = dict(l.split("=", 1) for l in (root / "release/pins").read_text().splitlines() if "=" in l and l[0] != "#")
TOOL = r'''#!/usr/bin/env python3
import json, os, plistlib, re, shutil, struct, subprocess, sys
from pathlib import Path
me, a = Path(sys.argv[0]).name, sys.argv[1:]; D = Path(os.environ["PLACE"]); wrong = os.environ.get("WRONG", "")
if me == "uname": print("Darwin arm64" if a == ["-sm"] else "Darwin")
if me == "blood": print("blood %s stand-in" % os.environ["PIN"])
if me == "shasum": sys.exit(subprocess.run(["sha256sum", *a[2:]]).returncode)
if me == "lipo":
    if not Path(a[-1]).is_file(): sys.exit("no such file")
    print("arm64" if wrong == "no program for the older watches" else "arm64 arm64_32")
if me == "security":
    sys.stdout.buffer.write(Path(a[-1]).read_bytes())
reg = D / "signed.json"; known = json.loads(reg.read_text()) if reg.exists() else {}
if me == "codesign":
    if "-d" in a:
        team, may = known.get(str(Path(a[-1]).resolve()), ("none", {}))
        if "--entitlements" in a: sys.stdout.buffer.write(plistlib.dumps(may))
        else: print(f"Identifier=x\nTeamIdentifier={team}", file=sys.stderr)
if me == "xcodebuild":
    if "-version" in a: print("Xcode 0"); sys.exit()
    team = next(x.split("=")[1] for x in a if x.startswith("DEVELOPMENT_TEAM=")); if_allowed = "-allowProvisioningUpdates" in a
    if if_allowed: sys.exit("place: the script lets Xcode make profiles")
    pbx = Path("VultiBlood.xcodeproj/project.pbxproj").read_text(); app = Path(a[a.index("-derivedDataPath") + 1]) / "Build/Products/Release-iphoneos/VultiBlood.app"; app.mkdir(parents=True)
    of = lambda k: re.search(rf"\b{k} = \"?([^;\"]+)", pbx)[1]
    yml = Path("project.yml").read_text(); ID = re.search(r"PRODUCT_BUNDLE_IDENTIFIER: (\S+)", yml)[1]
    num = of("CURRENT_PROJECT_VERSION") if wrong != "another number" else "9"
    def bundle(at, plist, ident, ents, program, name):
        at.mkdir(parents=True, exist_ok=True); s = Path(plist).read_text()
        for k, v in (("PRODUCT_BUNDLE_IDENTIFIER", ident), ("MARKETING_VERSION", of("MARKETING_VERSION")), ("CURRENT_PROJECT_VERSION", num if name == "VultiWatch" else of("CURRENT_PROJECT_VERSION")), ("EXECUTABLE_NAME", name), ("PRODUCT_NAME", name), ("DEVELOPMENT_LANGUAGE", "en"), ("VB_CAPTURE", "allowed")):
            s = s.replace(f"$({k})", v)
        i = plistlib.loads(s.encode()); i["CFBundleIdentifier"] = ident
        if name == "VultiWatch": i |= {"MinimumOSVersion": of("WATCHOS_DEPLOYMENT_TARGET"), "CFBundleSupportedPlatforms": ["WatchOS"]}
        (at / "Info.plist").write_bytes(plistlib.dumps(i)); (at / name).write_bytes(program)
        t = "AAAAAAAAAA" if wrong == "another team" and name == "VultiWatch" else team
        may = ({"get-task-allow": True} if wrong != "no debugger" else {}) | (plistlib.loads(Path(ents).read_bytes()) if ents else {}) | {"application-identifier": f"{t}.{ident}", "com.apple.developer.team-identifier": t}
        if wrong == "a keychain group less" and name == "VultiBlood": may["keychain-access-groups"] = may["keychain-access-groups"][1:]
        if wrong == "the watch stores in another group" and name == "VultiWatch": may["keychain-access-groups"] = [f"{t}.{ID}.shared"]
        known[str(at.resolve())] = (t, may)
    def slice_(cpu, least, body):
        wide = cpu[0] == 0x0100000C; c = struct.pack("<IIIIII", 0x32, 24, 4, least[0] << 16 | least[1] << 8, 0, 0); n = b"/usr/lib/libSystem.B.dylib\0"; n += b"\0" * (-(24 + len(n)) % 8); c += struct.pack("<IIIIII", 0x0C, 24 + len(n), 24, 0, 0, 0) + n
        return struct.pack("<IIIIIII", 0xFEEDFACF if wide else 0xFEEDFACE, *cpu, 2, 2, len(c), 0) + (b"\0" * 4 if wide else b"") + c + body
    bundle(app, "Info.plist", ID, "App.entitlements", b"program", "VultiBlood")
    if wrong != "no list of the watch's parts": shutil.copy("notices/licences-watch.txt", app)
    for n, tail in (("VultiAutoFill", ".autofill"), ("VultiShare", ".share")): bundle(app / f"PlugIns/{n}.appex", n + ".plist", ID + tail, n + ".entitlements", b"program", n)
    src = Path("../watch"); key = re.search(r'PasscodeKeychain\(service: "([^"]*)"', (src / "apple/Watch/WatchModel.swift").read_text())[1]
    if wrong == "another key service": key = "org.vulti.blood.watch"
    body = b"\0/rustc/0/library/core/src/a.rs\0" + key.encode() + b"\0"; both = [slice_((0x0100000C, 0), (26, 0), body), slice_((0x0200000C, 1), (10, 0), body)]
    if wrong == "no program for the older watches": both = both[:1]
    out, at, rest = struct.pack(">II", 0xCAFEBABE, len(both)), 8 + 20 * len(both), b""
    for s in both: out += struct.pack(">IIIII", *struct.unpack("<II", s[4:12]), at + len(rest), len(s), 0); rest += s
    w = app / "Watch/VultiWatch.app"; bundle(w, "VultiWatch.plist", ID + ".watch", None, out + rest, "VultiWatch")
    shutil.copytree(src / "i18n/words", w / "words"); shutil.copy(src / "i18n/core.json", w); shutil.copy(src / "apple/Privacy/PrivacyInfo.xcprivacy", w); (w / "Assets.car").write_bytes(b"BOMStore"); (w / "embedded.mobileprovision").write_bytes(b"get-task-allow")
    # The extension for the watch's face, and what may be wrong with it.
    if wrong.startswith("face"):
        def face(name="VultiFace", tail=".watch.face", n=None, more=None, who=None):
            x = w / f"PlugIns/{name}.appex"; x.mkdir(parents=True); i = ID + tail; t = who or team
            (x / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": i, "CFBundlePackageType": "XPC!", "CFBundleShortVersionString": of("MARKETING_VERSION"), "CFBundleVersion": n or num, "MinimumOSVersion": of("WATCHOS_DEPLOYMENT_TARGET"), "CFBundleSupportedPlatforms": ["WatchOS"],
                                                           "CFBundleExecutable": name, "NSExtension": {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}}))
            (x / name).write_bytes(out + rest.replace(key.encode(), b"x" * len(key)).replace(b"/library/core/src/a.rs", b"-" * 22))
            known[str(x.resolve())] = (t, {"get-task-allow": True, "application-identifier": f"{t}.{i}", "com.apple.developer.team-identifier": t} | (more or {}))
        if wrong == "face": face()
        if wrong == "face, its own group said": face(more={"keychain-access-groups": [f"{team}.{ID}.watch.face"]})
        if wrong == "face, the watch's group": face(more={"keychain-access-groups": [f"{team}.{ID}.watch"]})
        if wrong == "face, an app group": face(more={"com.apple.security.application-groups": [f"group.{ID}.shared"]})
        if wrong == "face, another right": face(more={"aps-environment": "development"})
        if wrong == "face, another team": face(who="AAAAAAAAAA")
        if wrong == "face, another number": face(n="9")
        if wrong == "face, another id": face(tail=".watch.more")
        if wrong == "face, two": face(); face("Second")
    if wrong == "no watch app": shutil.rmtree(app / "Watch")
    reg.write_text(json.dumps(known))
'''
for n in ("uname", "blood", "shasum", "lipo", "security", "codesign", "xcodebuild", "xcrun"): (B / n).write_text(TOOL); (B / n).chmod(0o755)
# These two read a real program, which there is none of here.
real = shutil.which("python3"); (B / "python3").write_text(f'#!/bin/sh\ncase "$*" in *setup-codes.py*|*privacy.py*) exit 0 ;; esac\nexec {real} "$@"\n'); (B / "python3").chmod(0o755)
for f in ("blood/seed/blood", "blood/fork/blood"): (W / f).parent.mkdir(parents=True); shutil.copy(B / "blood", W / f)
(W / "blood/of").write_text(pin["BLOOD_COMPILER"] + "\n"); (W / "blood/src").mkdir()
import plistlib
def kit(at, archs):
    at.mkdir(parents=True); (at / "Info.plist").write_bytes(plistlib.dumps({"AvailableLibraries": [{"SupportedPlatform": "watchos", "SupportedArchitectures": archs}]})); return at
def total(at):
    import hashlib
    one = "".join(f"{hashlib.sha256(f.read_bytes()).hexdigest()}  ./{f.relative_to(at)}\n" for f in sorted(at.rglob("*"), key=lambda f: f"./{f.relative_to(at)}".encode()) if f.is_file())
    return hashlib.sha256(one.encode()).hexdigest()
both, less = kit(d / "both/VultiFFI.xcframework", ["arm64", "arm64_32"]), kit(d / "less/VultiFFI.xcframework", ["arm64"])
home = d / "home"; P = home / "Library/MobileDevice/Provisioning Profiles"; P.mkdir(parents=True)
import datetime
def profile(team, id_, groups, fills, name, days=90, kind="development"):
    e = {"application-identifier": f"{team}.{id_}", "keychain-access-groups": [team + ".*"]}
    if groups: e["com.apple.security.application-groups"] = groups
    if kind == "development": e["get-task-allow"] = True
    if fills: e["com.apple.developer.authentication-services.autofill-credential-provider"] = True
    (P / (name + ".mobileprovision")).write_bytes(plistlib.dumps({"Entitlements": e, "ExpirationDate": datetime.datetime.now() + datetime.timedelta(days), **({} if kind == "store" else {"ProvisionedDevices": ["x"]})}))
def four(team, id_):
    for f in P.iterdir(): f.unlink()
    g = [f"group.{id_}.shared"]; profile(team, id_, g, True, "a"); profile(team, id_ + ".autofill", g, True, "b"); profile(team, id_ + ".share", g, False, "c"); profile(team, "*", None, False, "w")
head = subprocess.run(["git", "-C", str(root), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
base = {**{k: v for k, v in os.environ.items() if not k.startswith(("VB_", "VULTI", "REPLACES", "BLOOD"))}, "PATH": f"{B}:{os.environ['PATH']}", "HOME": str(home), "W": str(W), "PLACE": str(d), "PIN": pin["BLOOD"], "BLOOD_SRC": os.environ.get("BLOOD_SRC", str(root)),
        "VULTI": str(vulti), "VB_PROJECT_ONLY": "1", "WATCH_KIT": str(both), "WATCH_KIT_SHA256": total(both), "PROGRAM": os.environ.get("PROGRAM", head), "USER": "place", "LOGNAME": "place"}
TRUE = {"REPLACES_RELEASED": "yes", "VULTI_TEAM": "5BP27CHH4Y", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-"}
faults = 0
def go(what, why=None, **env):
    global faults
    shutil.rmtree(d / "last", ignore_errors=True)
    for p in W.glob("iphone-*"): shutil.rmtree(p)
    r = subprocess.run(["sh", str(root / "scripts/test-now/iphone-release.sh")], env={**base, **env}, capture_output=True, text=True); text = r.stdout + r.stderr
    good = r.returncode == 0 and "NOTHING IS INSTALLED" in text if why is None else r.returncode != 0 and why in text and "NOTHING IS INSTALLED" not in text
    print(("made" if why is None else "refused") + f": {what}" if good else f"NO: {what}: exit {r.returncode}\n{text[-2500:]}"); faults += not good
    return text
try:
    team = "243DQ8379V"; up = "org.vulti.blood.upgrade"; four(team, up)
    t = go("the rehearsal"); print(t[t.find("iphone-release:"):].replace(str(d), "…"))
    app = next(W.glob("iphone-*/dd/Build/Products/Release-iphoneos/VultiBlood.app"), None)
    for w, why in (("another team", "the watch app: is signed for the team AAAAAAAAAA"), ("another number", "the watch app: has the number 9"), ("a keychain group less", "the app: has the keychain groups"), ("the watch stores in another group", "stores its keys in"),
                   ("another key service", "keeps its keys under org.vulti.blood.watch, not"), ("no program for the older watches", "its watch app is for arm64, and not for arm64_32"), ("no watch app", "no watch app in it")): go(w, why, WRONG=w)
    # This script carries 26.9's own watch app: signed as it should be, the extension is still refused in that one (release/watchos.py).
    for w in ("face", "face, its own group said"): t = go(w, "own watch app has no extension", WRONG=w); faults += "inside the watch app org.vulti.blood.upgrade.watch.face, with no right but its id" not in t
    for w, why in (("face, the watch's group", "the watch's face: may keychain-access-groups"), ("face, an app group", "the watch's face: may com.apple.security.application-groups"), ("face, another right", "the watch's face: may aps-environment"), ("face, another team", "the watch's face: is signed for the team AAAAAAAAAA"),
                   ("face, another number", "the watch's face: has the number 9"), ("face, another id", "nothing may be there but org.vulti.blood.upgrade.watch.face, once"), ("face, two", "nothing may be there but")): go(w, why, WRONG=w)
    go("a core for the newer watches alone", "has arm64 for a watch", WATCH_KIT=str(less), WATCH_KIT_SHA256=total(less))
    go("a core from outside that nobody named", "WATCH_KIT_SHA256 has to say which", WATCH_KIT_SHA256=""); go("another core than the one named", "the watch's core", WATCH_KIT_SHA256="0" * 64)
    mine = W / "watch-core-26.9-mapped/bindings/ios/VultiFFI.xcframework"; shutil.copytree(both, mine); (W / "watch-core.rustc").write_text("rustc stand-in\n")
    go("a kept core without its sum", "not known", WATCH_KIT="", WATCH_KIT_SHA256=""); (W / "watch-core.sha256").write_text(total(both) + "\n"); go("the rehearsal with the core kept here", WATCH_KIT="", WATCH_KIT_SHA256="")
    (mine / "more").write_text("x"); go("a kept core that was changed", "the watch's core", WATCH_KIT="", WATCH_KIT_SHA256="")
    go("no list of the watch's parts", "no list of whose work is in the watch app", WRONG="no list of the watch's parts")
    go("another app than the one that was tried", "this is not the app of", PROGRAM=subprocess.run(["git", "-C", str(root), "log", "-2", "--format=%H", "--", "blood/ui_app/screens"], capture_output=True, text=True).stdout.split()[-1])
    (P / "b.mobileprovision").unlink(); go("no profile for AutoFill", "no development profile of 243DQ8379V for org.vulti.blood.upgrade.autofill"); four(team, up)
    (P / "w.mobileprovision").unlink(); profile(team, up + ".watch", None, False, "s", kind="store"); go("a store's profile for the watch", "it is a store's, and this build is signed for development: such an app goes onto no phone directly"); four(team, up)
    profile(team, up + ".share", [f"group.{up}.shared"], False, "c", kind="ad hoc"); go("an ad hoc profile for Share", "it is ad hoc, and this build"); four(team, up)
    profile(team, up, [f"group.{up}.shared"], True, "a", days=-1); go("a profile that has run out", "it has run out"); four(team, up)
    # 26.9 as it was signed: made here, with its names, the number 9, the two rights more that it has, and a debugger allowed or not.
    def old(name, team="5BP27CHH4Y", number="9", debug=True, id_="org.vulti.app"):
        o = d / name / "Vulti.app"; reg = d / "signed.json"; known = json.loads(reg.read_text())
        for at, tail, keys, groups, more in ((o, "", [f"{team}.{id_}", f"{team}.{id_}.shared"], True, {"com.apple.developer.authentication-services.autofill-credential-provider": True, "com.apple.developer.associated-domains": ["applinks:vulti.org"], "com.apple.developer.networking.HotspotConfiguration": True}),
                (o / "PlugIns/VultiAutoFill.appex", ".autofill", [f"{team}.{id_}.shared"], True, {"com.apple.developer.authentication-services.autofill-credential-provider": True}), (o / "PlugIns/VultiShareAction.appex", ".share", [f"{team}.{id_}.shared"], True, {}), (o / "Watch/VultiWatch.app", ".watch", None, False, {})):
            at.mkdir(parents=True, exist_ok=True); (at / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": id_ + tail, "CFBundleVersion": number}))
            known[str(at.resolve())] = (team, more | {"application-identifier": f"{team}.{id_}{tail}", "com.apple.developer.team-identifier": team} | ({"keychain-access-groups": keys} if keys else {}) | ({"com.apple.security.application-groups": [f"group.{id_}.shared"]} if groups else {}) | ({"get-task-allow": True} if debug else {}))
        reg.write_text(json.dumps(known)); return str(o)
    TRUE["OLD"] = old("o1")
    for v in list(TRUE)[1:]: go(f"the released app's place without {v}", f"{v} is not set", **{k: x for k, x in TRUE.items() if k != v})
    go("the released app's place with the lab's team", "not the released app's team", **{**TRUE, "VULTI_TEAM": team})
    go("the released app's place without its profiles", "no development profile of 5BP27CHH4Y for org.vulti.app on this Mac", **TRUE)
    four(TRUE["VULTI_TEAM"], "org.vulti.app"); t = go("in the released app's place, held against a 26.9", **TRUE); print(t[t.find("iphone-release:"):].replace(str(d), "…"))
    for what, why, o in (("a released one with a higher number", "is not above the released one's 9999", old("o2", number="9999")), ("a released one of another team", "its team: 5BP27CHH4Y, and of the released one BBBBBBBBBB", old("o3", team="BBBBBBBBBB")),
                         ("a debugger allowed, and not in the released one", "a debugger may attach to it, and not to the released one", old("o4", debug=False))): go(what, why, **{**TRUE, "OLD": o})
    now = next(l[6:] for l in (root / "release/version").read_text().splitlines() if l.startswith("BUILD="))
    go("a released one a little above this, by a second part", f"is not above the released one's {now}.1", **{**TRUE, "OLD": old("o6", number=now + ".1")}); go("a released one of the same number", "is not above the released one's", **{**TRUE, "OLD": old("o7", number=now)})
    go("a released one a little below, by a second part", **{**TRUE, "OLD": old("o8", number=f"{int(now) - 1}.1")})
    go("no debugger in either", **{**TRUE, "OLD": old("o5", debug=False), "WRONG": "no debugger"})
    for w, why in (("another key service", "keeps its keys under org.vulti.blood.watch, not org.vulti.app.watch"), ("another team", "is signed for the team"), ("no program for the older watches", "its watch app is for arm64, and not for arm64_32")): go(w + ", in the released app's place", why, WRONG=w, **TRUE)
finally: shutil.rmtree(d)
print("place: faults", faults); sys.exit(faults > 0)
