#!/bin/sh
# check.sh VULTI     the phone's Xcode project without a Mac: project.sh with VB_PROJECT_ONLY, once without the watch app and once with it, and what the
# project says of both; and with the watch app of an update in the released app's place. VULTI: a checkout of vultisig/vulti at v26.9, only read. On the PATH: XcodeGen 2.49.0 (on Linux built from its source by Swift 6.4).
# watch/drop-in.sh's text steps run on a copy; the library in it is a stand-in. Nothing is compiled: that it builds, only Xcode says.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..; vulti=$(cd "${1:?a checkout of vultisig/vulti at v26.9}" && pwd)
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-project.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
# A checkout as the watch's scripts leave it: `watch FOLDER blood|released [ID NAME]`. The libraries are stand-ins, told apart by the processors they say they have.
kit() { at=$1; shift; mkdir -p "$at"; python3 -c 'import plistlib, sys; plistlib.dump({"AvailableLibraries": [{"SupportedPlatform": "watchos", "SupportedArchitectures": sys.argv[2:]}, {"SupportedPlatform": "watchos", "SupportedPlatformVariant": "simulator", "SupportedArchitectures": ["arm64", "arm64_32"]}]}, open(sys.argv[1], "wb"))' "$at/Info.plist" "$@"; }
watch() {
    w=$d/$1 core=$2; shift 2; mkdir "$w"; for f in apple i18n bindings; do cp -R "$vulti/$f" "$w/"; done; mkdir "$w/site"; cp "$vulti/site/licences.txt" "$w/site/"
    if [ "$core" = released ]; then python3 "$root/watch/project.py" "$w" --rust "$@" >/dev/null; kit "$w/bindings/ios/VultiFFI.xcframework" arm64 arm64_32; return; fi
    python3 "$root/watch/project.py" "$w" --floor 10.4 "$@" >/dev/null
    b=$w/bindings/blood; mkdir -p "$b"; cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$b/"
    python3 "$root/watch/internal-wrapper-local.py" "$b/vulti_ffi.swift" >/dev/null; python3 "$root/watch/words-watch-local.py" "$w" --apply >/dev/null
    python3 "$root/checks/notices/parts.py" put watch "$b/words" >/dev/null; kit "$b/VultiBloodWatch.xcframework" arm64
}
# The project with the installed app's names; they are in no test build but on purpose (release/names.py).
export VB_KIND=test VB_OVER_INSTALLED=yes VB_PROJECT_ONLY=1 VULTI="$vulti" USER="${USER:-check}" LOGNAME="${LOGNAME:-check}"
refused() { what=$1 why=$2; shift 2; if "$@" > "$d/said" 2>&1; then echo "check: taken: $what" >&2; exit 1; fi; grep -q -- "$why" "$d/said" || { echo "check: refused, but not for this: $what" >&2; tail -3 "$d/said" >&2; exit 1; }; rm -rf "$d/no"; }
make() { sh "$here/project.sh" "$d/$1"; }
watch v blood; watch o blood --id org.example.one --name "Vulti One"
make without >/dev/null
( export VULTI_WATCH="$d/v"; make with >/dev/null; export VB_APP_ID=org.vulti.app; refused "the released app's id" "not org.vulti.app.watch" make no )
( export VB_APP_ID=org.example.one VB_TEAM=TEAM123456 VULTI_WATCH="$d/o"; make other >/dev/null )
( export VULTI_WATCH="$vulti"; refused "a checkout without the Blood core" "No bindings/blood" make no )
# The rehearsal's: the Blood watch app, and the released one as it is.
( unset VB_OVER_INSTALLED; export VB_TRIAL=upgrade; watch u blood; watch r released
  refused "a rehearsal without a watch app" "the rehearsal would take the one on the watch away" make no; ( export VB_NO_WATCH=yes; make bare >/dev/null 2>&1 )
  export VULTI_WATCH="$d/u"; make upgrade >/dev/null
  export VULTI_WATCH="$d/v"; refused "a watch app that keeps its keys under another name" "under org.vulti.blood.watch, not org.vulti.blood.upgrade.watch" make no
  export VULTI_WATCH="$d/r" VB_WATCH_CORE=released; make carried >/dev/null
  kit "$d/r/bindings/ios/VultiFFI.xcframework" arm64; refused "a released watch app without the older watches" "has arm64 for a watch" make no )
# In the released app's place, under its names: the project's text alone, as everything here. Such an app is built on the owner's word and by nobody else.
( unset VB_OVER_INSTALLED; export REPLACES_RELEASED=yes VB_KIND=release VB_GATE=1 VB_FOR=ios VULTI_APP_NAME=Vulti VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=com.vulti.host VULTI_TEAM=5BP27CHH4Y VULTI_CHROME_ID=- VULTI_EDGE_ID=-
  refused "an iPhone app without a watch app in the released app's place" "would take the one on the watch away" make no
  ( export VB_NO_WATCH=yes; refused "the same, asked for" "would take the one on the watch away" make no )
  watch t released; export VULTI_WATCH="$d/t" VB_WATCH_CORE=released; make theirs >/dev/null
  export VULTI_WATCH="$d/r"; refused "the rehearsal's watch app under the released app's names" "not org.vulti.app.watch" make no )
refused "the released app's id without the owner's switch" "does not go with REPLACES_RELEASED" python3 "$root/watch/project.py" "$vulti" --rust --id org.vulti.app --name Vulti
python3 - "$d" "$root" <<'P'
import plistlib, re, sys
from pathlib import Path
d, root = Path(sys.argv[1]), Path(sys.argv[2]); lab = root / "ios/lab"; sys.dont_write_bytecode = True; sys.path.insert(0, str(root / "checks")); bad = 0
def ok(what, yes):
    global bad
    if not yes: print("check: NO:", what); bad += 1
class Project:
    """An old-style property list, read as far as this needs it."""
    def __init__(s, f):
        s.t = f.read_text(); s.o = {m[1]: m[2] for m in re.finditer(r"^\t\t([0-9A-F]{24}) (?:/\*.*?\*/ )?= \{(.*?)\n?\t*\};$", s.t, re.S | re.M)}
    def named(s, isa, name): return next((k for k, v in s.o.items() if f"isa = {isa};" in v and re.search(rf'\bname = "?{re.escape(name)}"?;', v)), "")
    def list(s, k, field): m = re.search(rf"\b{field} = \((.*?)\);", s.o.get(k, ""), re.S); return re.findall(r"[0-9A-F]{24}", m[1]) if m else []
    def settings(s, target): c = re.search(r"buildConfigurationList = ([0-9A-F]{24})", s.o[target])[1]; return [s.o[k] for k in s.list(c, "buildConfigurations")]
    def files(s, target): return [re.search(r"path = \"?([^\";]+)", s.o[re.search(r"fileRef = ([0-9A-F]{24})", s.o[f])[1]])[1] for p in s.list(target, "buildPhases") for f in s.list(p, "files") if "fileRef" in s.o[f] and "path" in s.o[re.search(r"fileRef = ([0-9A-F]{24})", s.o[f])[1]]]
def at(which): return Project(d / which / "xcode/VultiBlood.xcodeproj/project.pbxproj")
p = at("without"); app = p.named("PBXNativeTarget", "VultiBlood")
ok("the app's target", app); ok("a failure leaves no crash file", any("no_dumps_apple.c" in f for f in p.files(app))); ok("WatchSeam.m is compiled", any("WatchSeam.m" in f for f in p.files(app))); ok("no watch without one", not p.named("PBXNativeTarget", "VultiWatch"))
ok("three frameworks", all(f"-framework {f}" in p.t for f in ("WatchConnectivity", "CoreBluetooth", "NearbyInteraction")))
flags = (Path(sys.argv[2]) / "ios/link-flags").read_text().strip()
for name in ("VultiBlood", "VultiAutoFill", "VultiShare"):
    s = p.settings(p.named("PBXNativeTarget", name)); r = [x for x in s if f'VB_SMALLER = "{flags}";' in x]
    ok(f"{name}: what nothing reaches is left out", len(s) == 2 and all("DEAD_CODE_STRIPPING = YES;" in x and "$(VB_SMALLER)" in x for x in s))
    ok(f"{name}: Release has the flags of ios/link-flags, and is stripped", len(r) == 1 and "DEPLOYMENT_POSTPROCESSING = YES;" in r[0] and "STRIP_INSTALLED_PRODUCT = YES;" in r[0])
for which, id_, team in (("with", "org.vulti.blood", "243DQ8379V"), ("other", "org.example.one", "TEAM123456"), ("upgrade", "org.vulti.blood.upgrade", "243DQ8379V"), ("carried", "org.vulti.blood.upgrade", "243DQ8379V"), ("theirs", "org.vulti.app", "5BP27CHH4Y")):
    released = which in ("carried", "theirs")
    p = at(which); app, w = p.named("PBXNativeTarget", "VultiBlood"), p.named("PBXNativeTarget", "VultiWatch")
    ok(f"{which}: the watch's target", w)
    if which != "other": ok("the app has the id that the watch follows", all(f"PRODUCT_BUNDLE_IDENTIFIER = {id_};" in s and f"DEVELOPMENT_TEAM = {team};" in s for s in p.settings(app)))
    if not w: continue
    ok(f"{which}: a watch app", 'productType = "com.apple.product-type.application"' in p.o[w] and all("SDKROOT = watchos" in s for s in p.settings(w)))
    ok(f"{which}: its id", all(f"PRODUCT_BUNDLE_IDENTIFIER = {id_}.watch;" in s for s in p.settings(w)))
    ok(f"{which}: its team", all(f"DEVELOPMENT_TEAM = {team};" in s for s in p.settings(w)))
    ok(f"{which}: floor and slice", all(("WATCHOS_DEPLOYMENT_TARGET = 10.0;" in s and 'ARCHS = "arm64 arm64_32";' in s) if released else ("WATCHOS_DEPLOYMENT_TARGET = 26.0;" in s and "ARCHS = arm64;" in s) for s in p.settings(w)))
    embeds = [p.o[k] for k in p.list(app, "buildPhases") if "PBXCopyFilesBuildPhase" in p.o[k] and "/Watch" in p.o[k]]
    ok(f"{which}: the app has it in its Watch folder", len(embeds) == 1 and "$(CONTENTS_FOLDER_PATH)/Watch" in embeds[0])
    ok(f"{which}: and waits for it", any(w in p.o[k] for k in p.list(app, "dependencies")))
    f = p.files(w); ok(f"{which}: its sources", all(any(x in y for y in f) for x in ("VultiWatchApp.swift", "CosignWatch.swift", "SystemLink.swift", "vulti_ffi.swift", "PrivacyInfo.xcprivacy", "core.json", "words")))
    ok(f"{which}: one core, and the right one", any("VultiFFI" in y for y in f) == released and any("VultiBloodWatch" in y for y in f) != released)
    tree = {"with": "v", "other": "o", "upgrade": "u", "carried": "r", "theirs": "t"}[which]
    ok(f"{which}: its keys", (d / tree / "apple/Watch/WatchModel.swift").read_text().count(f'PasscodeKeychain(service: "{id_}.watch")') == 1)
    ok(f"{which}: whose work is in the released watch app, and only then", (d / which / "xcode/notices/licences-watch.txt").is_file() == released and any("licences-watch.txt" in y for y in p.files(app)) == released)
    i = plistlib.load(open(d / which / "xcode/VultiWatch.plist", "rb")); ok(f"{which}: its companion", i["WKCompanionAppBundleIdentifier"] == id_)
# The app's icon, by its colour and not by its name (checks/iphone_icon.py): gold under the released name; every other name keeps the tree's own. One, in what
# XcodeGen read and in what it made.
import iphone_icon
own = iphone_icon.named(lab / "project.yml")
for which in ("without", "with", "other", "bare", "upgrade", "carried", "theirs"):
    x = d / which / "xcode"; n = iphone_icon.named(x / "project.yml"); q = at(which)
    ok(f"{which}: its icon is {n}", iphone_icon.colour(iphone_icon.picture(x / n)) == "gold" if which == "theirs" else n == own)
    ok(f"{which}: its icon in the Xcode project", [f.rsplit("/", 1)[-1] for f in q.files(q.named("PBXNativeTarget", "VultiBlood")) if f.endswith((".icon", ".xcassets"))] == [n.rsplit("/", 1)[1]])
print("check: faults", bad); sys.exit(bad > 0)
P
