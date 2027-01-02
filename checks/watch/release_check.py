#!/usr/bin/env python3
"""release_check.py <arm64_32 program or library of Blood's core> [the Rust's library]      does release/check.py's kind `watch` see what it should?

VultiWatch.app can be built on a Mac alone. Here one is put together as Xcode does it: Info.plist from the checkout's own after watch/project.py, its files, and
a program of two slices whose bytes after the header are the core's (the first argument) and the call names of the Swift over it. That one has to pass; then
it is broken in one place at a time, and each has to be refused with its reason. It says nothing of a real VultiWatch.app: that one is looked at on the Mac.
Needs VULTI: a checkout of vultisig/vulti, v26.9 (read alone)."""
import os, plistlib, re, shutil, struct, subprocess, sys, tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]; core = Path(sys.argv[1]).read_bytes(); rust = Path(sys.argv[2]).read_bytes() if len(sys.argv) > 2 else None
ver = dict(re.findall(r"(?m)^(VERSION|BUILD)=(\S+)$", (root / "release/version").read_text()))
work = Path(tempfile.mkdtemp(prefix="watch-release-"))


def slice_(cpu, system=4, least=None, body=b"", loads=("/System/Library/Frameworks/SwiftUI.framework/SwiftUI", "/usr/lib/libSystem.B.dylib")):
    least = least or ((26, 0) if cpu[0] == 0x0100000C else (10, 4)); cmds = struct.pack("<IIIIII", 0x32, 24, system, least[0] << 16 | least[1] << 8, 11 << 16, 0)
    for l in loads: n = l.encode() + b"\0"; n += b"\0" * (-(24 + len(n)) % 8); cmds += struct.pack("<IIIIII", 0x0C, 24 + len(n), 24, 0, 0, 0) + n
    wide = cpu[0] == 0x0100000C
    return struct.pack("<IIIIIII", 0xFEEDFACF if wide else 0xFEEDFACE, *cpu, 2, 1 + len(loads), len(cmds), 0) + (b"\0" * 4 if wide else b"") + cmds + body


def fat(all_):
    out, at = struct.pack(">II", 0xCAFEBABE, len(all_)), 8 + 20 * len(all_); body = b""
    for s in all_: cpu, sub = struct.unpack("<II", s[4:12]); out += struct.pack(">IIIII", cpu, sub, at + len(body), len(s), 0); body += s
    return out + body


ARM64, ARM32 = (0x0100000C, 0), (0x0200000C, 1)
SWIFT = b"\0vb_mac_new_pq_identity_seed\0org.vulti.blood.watch\0"
whole = lambda **k: fat([slice_(ARM64, body=SWIFT + core, **k), slice_(ARM32, body=SWIFT + core, **k)])

# The checkout as drop-in.sh changes it, for its Info.plist and its files.
co = work / "co"; co.mkdir()
with subprocess.Popen(["git", "-C", os.environ["VULTI"], "archive", "HEAD", "apple", "i18n"], stdout=subprocess.PIPE) as a: subprocess.run(["tar", "-xf", "-", "-C", str(co)], stdin=a.stdout, check=True)
subprocess.run([sys.executable, str(root / "watch/project.py"), str(co)], check=True, stdout=subprocess.DEVNULL)
said = (co / "apple/Watch/Info.plist").read_text()
yml = (co / "apple/project.yml").read_text(); block = yml[yml.index("\n  VultiWatch:\n    type: application"):]
of = lambda key, text=yml: re.search(rf'{key}: "?([^"\n]+)"?', text)[1]
for a, b in (("DEVELOPMENT_LANGUAGE", "en"), ("EXECUTABLE_NAME", "VultiWatch"), ("PRODUCT_NAME", "VultiWatch"), ("PRODUCT_BUNDLE_IDENTIFIER", of("PRODUCT_BUNDLE_IDENTIFIER", block)),
             ("MARKETING_VERSION", of("MARKETING_VERSION")), ("CURRENT_PROJECT_VERSION", of("CURRENT_PROJECT_VERSION"))): said = said.replace(f"$({a})", b)
info = plistlib.loads(said.encode()); info |= {"MinimumOSVersion": of("watchOS"), "CFBundleSupportedPlatforms": ["WatchOS"], "DTPlatformName": "watchos"}


def bundle(at, plist=info, program=None):
    app = at / "VultiWatch.app"; app.mkdir(parents=True)
    (app / "Info.plist").write_bytes(plistlib.dumps(plist, fmt=plistlib.FMT_BINARY)); (app / "PkgInfo").write_text("APPL????"); (app / "Assets.car").write_bytes(b"BOMStore")
    shutil.copytree(co / "i18n/words", app / "words"); shutil.copy(co / "i18n/core.json", app); shutil.copy(co / "apple/Privacy/PrivacyInfo.xcprivacy", app); subprocess.run([sys.executable, str(root / "checks/notices/parts.py"), "put", "watch", str(app / "words")], check=True, stdout=subprocess.DEVNULL)
    for l in (co / "apple/Watch").glob("*.lproj"): shutil.copytree(l, app / l.name)
    (app / "VultiWatch").write_bytes(program or whole()); return app


def look(at):
    r = subprocess.run([sys.executable, str(root / "release/check.py"), "watch", str(at)], capture_output=True, text=True); return r.returncode, r.stdout + r.stderr


good = bundle(work / "good"); code, text = look(work / "good")
print(("passes" if code == 0 else "DOES NOT PASS") + ": the whole one: " + text.strip().splitlines()[-1]); bad = code != 0
if bad: print(text)
P = lambda **k: (lambda app: (app / "Info.plist").write_bytes(plistlib.dumps({x: y for x, y in {**info, **k}.items() if y is not None})))
X = lambda f: (lambda app: (app / "VultiWatch").write_bytes(f()))
W = lambda name, b=b"x": (lambda app: ((app / name).parent.mkdir(exist_ok=True), (app / name).write_bytes(b)))
D = lambda name: (lambda app: (app / name).unlink())
ADD = lambda text: X(lambda: fat([slice_(ARM64, body=SWIFT + core), slice_(ARM32, body=SWIFT + core + text)]))
one = bundle(work / "one", program=slice_(ARM32, body=SWIFT + core)); os.environ["VB_REHEARSAL"] = "yes"; code, text = look(work / "one"); del os.environ["VB_REHEARSAL"]
print(("passes" if code == 0 else "DOES NOT PASS") + ": a rehearsal of arm64_32 alone"); bad |= code != 0
CASES = [
    ("the released app's own identifier", P(CFBundleIdentifier="org.vulti.app.watch"), "CFBundleIdentifier is"),
    ("another phone app's watch", P(WKCompanionAppBundleIdentifier="org.vulti.app"), "WKCompanionAppBundleIdentifier is"),
    ("the released app's version", P(CFBundleShortVersionString="26.9", CFBundleVersion="9"), "is not release/version's"),
    ("another floor in the plist", P(MinimumOSVersion="10.0"), "MinimumOSVersion is"),
    ("built for the simulator, by its plist", P(CFBundleSupportedPlatforms=["WatchSimulator"]), "it is built for"),
    ("Bluetooth with no word why", P(NSBluetoothAlwaysUsageDescription=None), "NSBluetoothAlwaysUsageDescription is not said"),
    ("a simulator's program", X(lambda: whole(system=9)), "the simulator"),
    ("an arm64 slice for watches that have none", X(lambda: whole(least=(10, 4))), "arm64: is for watchOS 10.4"),
    ("a program for watchOS 10.0", X(lambda: whole(least=(10, 0))), "is for watchOS 10.0"),
    ("no arm64_32", X(lambda: fat([slice_(ARM64, body=SWIFT + core)])), "is for arm64, not"),
    ("no arm64", X(lambda: slice_(ARM32, body=SWIFT + core)), "is for arm64_32, not"),
    ("a slice without Blood's core", X(lambda: fat([slice_(ARM64, body=SWIFT + core), slice_(ARM32, body=core.replace(b"vb_mac_new_pq_identity_seed", b"-" * 27) + SWIFT[28:])])), "arm64_32: does not hold Blood's core"),
    ("XCTest loaded", X(lambda: whole(loads=("/usr/lib/libSystem.B.dylib", "@rpath/XCTest.framework/XCTest"))), "loads @rpath/XCTest"),
    ("a Debug build's library beside it", W("VultiWatch.debug.dylib"), "VultiWatch.debug.dylib: a file that is not"),
    ("a vault left in the bundle", W("words/vault.bin"), "words/vault.bin: a file that is not"),
    ("keys under the released app's name", X(lambda: fat([slice_(ARM64, body=SWIFT + core), slice_(ARM32, body=SWIFT.replace(b"org.vulti.blood.watch", b"org.vulti.app.watch") + core)])), "keeps its keys under org.vulti.app.watch, not org.vulti.blood.watch"),
    ("no notices", D("words/THIRD-PARTY-NOTICES.md"), "has no THIRD-PARTY-NOTICES.md"),
    ("other notices", W("words/THIRD-PARTY-NOTICES.md", b"none " * 400), "is not what checks/notices/parts.py makes"),
    ("no NOTICE", D("words/NOTICE"), "has no NOTICE"),
    ("no privacy manifest", D("PrivacyInfo.xcprivacy"), "PrivacyInfo.xcprivacy is missing"),
    ("the timing program in it", ADD(b"KeyShare.deviceId, epoch, vaultPublicKey"), "timing program"),
    ("the first-call program in it", ADD(b"smoke: FAILED"), "first-call program"),
    ("a Debug build, by its log", ADD(b"org.vulti.net\0"), "a Debug build alone"),
    ("the tests' driver in it", ADD(b"VULTI_XFER"), "the tests' driver"),
    ("a debugger may attach", ADD(b"<key>get-task-allow</key><true/>"), "a debugger may attach"),
    ("nothing there", lambda app: shutil.rmtree(app), "holds no watch app"),
]
# The extension for the watch's face: none, or that one (watchos.py, face).
FACE = {"CFBundleIdentifier": info["CFBundleIdentifier"] + ".face", "CFBundlePackageType": "XPC!", "CFBundleShortVersionString": ver["VERSION"], "CFBundleVersion": ver["BUILD"], "MinimumOSVersion": info["MinimumOSVersion"],
        "CFBundleSupportedPlatforms": ["WatchOS"], "CFBundleExecutable": "VultiFace", "NSExtension": {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}}
def faced(app, name="VultiFace.appex", body=b"\0org.vulti.blood.watch.face\0", more=None, **k):
    x = app / "PlugIns" / name; x.mkdir(parents=True); own = {a: k.pop(a) for a in list(k) if a[0].isupper()}
    (x / "Info.plist").write_bytes(plistlib.dumps({a: b for a, b in {**FACE, **own}.items() if b is not None})); (x / "VultiFace").write_bytes(k.pop("program", None) or fat([slice_(ARM64, body=body, **k), slice_(ARM32, body=body, **k)]))
    if more: (x / more).parent.mkdir(exist_ok=True); (x / more).write_bytes(b"x")
F = lambda **k: (lambda app: faced(app, **k))
with_face = bundle(work / "faced"); faced(with_face); code, text = look(work / "faced"); bad |= code != 0
print(("passes" if code == 0 else "DOES NOT PASS") + ": with its extension for the watch's face" + ("" if code == 0 else "\n" + text))
CASES += [
    ("a face of another id", F(CFBundleIdentifier="org.vulti.blood.watch.faces"), "is org.vulti.blood.watch.faces: none may be in it but org.vulti.blood.watch.face"),
    ("the released app's face", F(CFBundleIdentifier="org.vulti.app.watch.face"), "none may be in it but org.vulti.blood.watch.face"),
    ("two of them", lambda app: (faced(app), faced(app, "Second.appex")), "more than once"), ("a second extension beside it", lambda app: (faced(app), faced(app, "More.appex", CFBundleIdentifier="org.vulti.blood.watch.more")), "PlugIns/More.appex is org.vulti.blood.watch.more"),
    ("a file in PlugIns", W("PlugIns/vault.bin"), "PlugIns/vault.bin is no extension"), ("a face that is no WidgetKit's", F(NSExtension={"NSExtensionPointIdentifier": "com.apple.intents-service"}), "not for WidgetKit"),
    ("a face of another number", F(CFBundleVersion="9"), "CFBundleVersion is '9'"), ("a face for an older watchOS", F(MinimumOSVersion="10.0"), "MinimumOSVersion is '10.0'"), ("a face that asks for Bluetooth", F(NSBluetoothAlwaysUsageDescription="x"), "it asks for nothing"),
    ("a file more in the face", F(more="words/en.json"), "words/en.json: a file that is not"), ("a face that asks the keychain", F(body=b"\0_SecItemCopyMatching\0"), "asks the keychain"), ("Blood's core in the face", F(body=SWIFT + core), "holds calls into Blood's core"),
    ("an app group in the face", F(body=b"\0group.org.vulti.blood.shared\0"), "names an app group"), ("a right to a group in the face", F(body=b"<key>com.apple.security.application-groups</key>"), "names an app group"),
    ("the watch app's keys in the face", F(body=b"\0org.vulti.blood.watch\0"), "names the keychain group"), ("a simulator's face", F(system=9), "is for system 9"), ("a face without the older watches", F(program=slice_(ARM64)), "is for arm64, not"),
    ("a face that loads what is not Apple's", F(loads=("@rpath/Other.framework/Other",)), "loads @rpath/Other"),
    ("an extension where none belongs", lambda app: (faced(app), (app / "PlugIns").rename(app / "Extensions")), "Extensions/VultiFace.appex/Info.plist: a file that is not"),
]
if rust: CASES.append(("the Rust core in one slice", X(lambda: fat([slice_(ARM64, body=SWIFT + core), slice_(ARM32, body=SWIFT + rust)])), "the Rust core"))
# 26.9's own watch app in our iPhone app, for the rehearsal (VB_TRIAL=upgrade) and, by its names alone, in the released app's place.
def released(at, id_, name, keys=None, **k):
    (at / "VultiWatch.app").mkdir(parents=True); app = at / "VultiWatch.app"; shutil.copytree(good, app, dirs_exist_ok=True); [(app / "words" / n).unlink() for n in ("NOTICE", "LICENSE", "THIRD-PARTY-NOTICES.md")]
    (app / "Info.plist").write_bytes(plistlib.dumps({**info, "CFBundleIdentifier": id_ + ".watch", "WKCompanionAppBundleIdentifier": id_, "CFBundleDisplayName": name, "MinimumOSVersion": "10.0", **k.pop("plist", {})}))
    # As the Mac makes them: the std came ready made for arm64, and was built with the core for arm64_32, its folder under another name (iphone-release.sh).
    key = b"\0" + (keys or id_ + ".watch").encode() + b"\0"; sixty_four = k.get("sixty_four", b"/rustc/0123/library/core/src/cell/once.rs"); thirty_two = k.get("thirty_two", b"/build/rust/library/std/src/sync/once.rs")
    (app / "VultiWatch").write_bytes(fat([slice_(ARM64, body=sixty_four + key), slice_(ARM32, least=(10, 0), body=thirty_two + key)])); return at
def told(at, **env):
    r = subprocess.run([sys.executable, str(root / "release/check.py"), "watch-released", str(at)], capture_output=True, text=True, env={**os.environ, **env}); return r.returncode, r.stdout + r.stderr
TRY, TRUE = {"VB_TRIAL": "upgrade"}, {"REPLACES_RELEASED": "yes", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host", "VULTI_TEAM": "5BP27CHH4Y", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-", "VB_FOR": "ios"}
REH, NAME = "org.vulti.blood.upgrade", "Vulti Upgrade Test"; carried = 0
for n, (what, args, kw, env, why) in enumerate([
    ("26.9's own, for the rehearsal", (REH, NAME), {}, TRY, None), ("26.9's own, in the released app's place", ("org.vulti.app", "Vulti"), {}, TRUE, None),
    ("its keys under Vulti Blood's name", (REH, NAME, "org.vulti.blood.watch"), {}, TRY, "keeps its keys under org.vulti.blood.watch"), ("the same in the released app's place", ("org.vulti.app", "Vulti", "org.vulti.blood.watch"), {}, TRUE, "keeps its keys under org.vulti.blood.watch, not org.vulti.app.watch"),
    ("no program for the older watches", (REH, NAME), {"first": -1, "only": 1}, TRY, "is for arm64, not"), ("the number of 26.9", (REH, NAME), {"plist": {"CFBundleVersion": "9"}}, TRY, "CFBundleVersion is"),
    ("the rehearsal's in the released app's place", (REH, NAME), {}, TRUE, "CFBundleIdentifier is"),
    ("both halves with a std that came ready made", (REH, NAME), {"thirty_two": b"/rustc/0123/library/core/src/cell/once.rs"}, TRY, None), ("both with one that was built", (REH, NAME), {"sixty_four": b"/build/rust/library/std/src/sync/once.rs"}, TRY, None),
    *[(f"{what}, in {which}", ("org.vulti.app", "Vulti"), {key: body}, TRUE, f"{which}: {why}") for key, which in (("sixty_four", "arm64"), ("thirty_two", "arm64_32")) for what, body, why in (
        ("Blood's core in place of the Rust one", core + SWIFT[:29], "does not hold the released app's core alone: Blood's is in it"), ("both cores", b"/rustc/0/library/core/src/a.rs\0" + SWIFT[:29], "does not hold the released app's core alone: Blood's is in it"),
        ("no core", b"nothing", "does not hold the released app's core alone: no Rust library is in it"), ("the bare word /rustc/", b"/rustc/", "does not hold the released app's core alone: no Rust"),
        ("the builder's folder", b"/Users/somebody/.rustup/toolchains/stable/lib/rustlib/src/rust/library/std/src/sync/once.rs", "names the folder of whoever built it, 1 times, as …/.rustup/toolchains"))]]):
    kw = dict(kw); only = kw.pop("only", 0); kw.pop("first", 0); at = released(work / f"r{n}", *args, **kw)
    if only: (at / "VultiWatch.app/VultiWatch").write_bytes(slice_(ARM64, body=b"/rustc/0/library/core/src/a.rs\0" + (REH + ".watch").encode() + b"\0"))
    code, text = told(at, **env); ok = code == 0 if why is None else code == 1 and why in text; carried += not ok
    print(f"{('passes' if why is None else 'refused') if ok else 'WRONG'}: {what}" + ("" if ok else "\n" + text.strip()[-700:]))
# The same extension in 26.9's watch app, under the phone app's id of that day.
for what, args, env, id_, why in (("26.9's own with the face, in the released app's place", ("org.vulti.app", "Vulti"), TRUE, "org.vulti.app.watch.face", None), ("the same with the test app's face", ("org.vulti.app", "Vulti"), TRUE, "org.vulti.blood.watch.face", "none may be in it but org.vulti.app.watch.face"),
                                  ("the rehearsal's with its own", (REH, NAME), TRY, REH + ".watch.face", None)):
    at = released(work / f"f{id_}{why is None}", *args); faced(at / "VultiWatch.app", CFBundleIdentifier=id_, MinimumOSVersion="10.0", program=fat([slice_(ARM64), slice_(ARM32, least=(10, 0))])); code, text = told(at, **env); ok = code == 0 if why is None else code == 1 and why in text; carried += not ok
    print(f"{('passes' if why is None else 'refused') if ok else 'WRONG'}: {what}" + ("" if ok else "\n" + text.strip()[-700:]))
bad |= carried > 0
missed = 0
for i, (what, do, why) in enumerate(CASES):
    at = work / f"b{i}"; app = bundle(at); (at / "beside").write_text("x"); do(app); code, text = look(at); ok = code == 1 and why in text; missed += not ok
    print(f"{'refused' if ok else 'NOT REFUSED'}: {what}" + ("" if ok else f"\n  {code} {text.strip()[-600:]}")); shutil.rmtree(at)
shutil.rmtree(work)
print(f"release check, watch: {len(CASES) - missed} of {len(CASES)} broken ones refused, the whole one {'NOT ' if bad else ''}passed"); sys.exit(bool(missed or bad))
