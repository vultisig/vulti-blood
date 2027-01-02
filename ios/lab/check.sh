#!/bin/sh
# check.sh VULTI     the phone's Xcode project without a Mac: project.sh with VB_PROJECT_ONLY, once without the watch app and once with it, and what the
# project says of both. VULTI: a checkout of vultisig/vulti at v26.9, only read. On the PATH: XcodeGen 2.49.0 (on Linux built from its source by Swift 6.4).
# watch/drop-in.sh's text steps run on a copy; the library in it is a stand-in. Nothing is compiled: that it builds, only Xcode says.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..; vulti=$(cd "${1:?a checkout of vultisig/vulti at v26.9}" && pwd)
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-project.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
mkdir "$d/v"; for f in apple i18n bindings; do cp -R "$vulti/$f" "$d/v/"; done
python3 "$root/watch/project.py" "$d/v" --floor 10.4 >/dev/null
b=$d/v/bindings/blood; mkdir -p "$b/VultiBloodWatch.xcframework"; cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$b/"
python3 "$root/watch/internal-wrapper-local.py" "$b/vulti_ffi.swift" >/dev/null; python3 "$root/watch/words-watch-local.py" "$d/v" --apply >/dev/null
python3 "$root/checks/notices/parts.py" put watch "$b/words" >/dev/null
echo '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict/></plist>' > "$b/VultiBloodWatch.xcframework/Info.plist"
# The project with the installed app's names; they are in no test build but on purpose (release/names.py).
export VB_KIND=test VB_OVER_INSTALLED=yes VB_PROJECT_ONLY=1 VULTI="$vulti" USER="${USER:-check}" LOGNAME="${LOGNAME:-check}"
sh "$here/project.sh" "$d/without" >/dev/null; VULTI_WATCH=$d/v sh "$here/project.sh" "$d/with" >/dev/null
VB_APP_ID=org.example.one VB_TEAM=TEAM123456 VULTI_WATCH=$d/v sh "$here/project.sh" "$d/other" >/dev/null
VB_OVER_INSTALLED= VB_TRIAL=upgrade VULTI_WATCH=$d/v sh "$here/project.sh" "$d/upgrade" >/dev/null
if VB_APP_ID=org.vulti.app VULTI_WATCH=$d/v sh "$here/project.sh" "$d/theirs" >/dev/null 2>&1; then echo "check: the released app's id was taken" >&2; exit 1; fi
if VULTI_WATCH=$vulti sh "$here/project.sh" "$d/raw" >/dev/null 2>&1; then echo "check: a checkout without the Blood core was taken" >&2; exit 1; fi
python3 - "$d" <<'P'
import plistlib, re, sys
from pathlib import Path
d = Path(sys.argv[1]); bad = 0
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
ok("the app's target", app); ok("WatchSeam.m is compiled", any("WatchSeam.m" in f for f in p.files(app))); ok("no watch without one", not p.named("PBXNativeTarget", "VultiWatch"))
ok("three frameworks", all(f"-framework {f}" in p.t for f in ("WatchConnectivity", "CoreBluetooth", "NearbyInteraction")))
ok("what nothing reaches is left out", all("DEAD_CODE_STRIPPING = YES;" in s for s in p.settings(app)))
ok("Release leaves out local names too", sum("-Wl,-x -Wl,-deduplicate" in s for s in p.settings(app)) == 1 and all("$(VB_SMALLER)" in s for s in p.settings(app)))
for which, id_, team in (("with", "org.vulti.blood", "243DQ8379V"), ("other", "org.example.one", "TEAM123456"), ("upgrade", "org.vulti.blood.upgrade", "243DQ8379V")):
    p = at(which); app, w = p.named("PBXNativeTarget", "VultiBlood"), p.named("PBXNativeTarget", "VultiWatch")
    ok(f"{which}: the watch's target", w)
    if which != "other": ok("the app has the id that the watch follows", all(f"PRODUCT_BUNDLE_IDENTIFIER = {id_};" in s and f"DEVELOPMENT_TEAM = {team};" in s for s in p.settings(app)))
    if not w: continue
    ok(f"{which}: a watch app", 'productType = "com.apple.product-type.application"' in p.o[w] and all("SDKROOT = watchos" in s for s in p.settings(w)))
    ok(f"{which}: its id", all(f"PRODUCT_BUNDLE_IDENTIFIER = {id_}.watch;" in s for s in p.settings(w)))
    ok(f"{which}: its team", all(f"DEVELOPMENT_TEAM = {team};" in s for s in p.settings(w)))
    ok(f"{which}: floor and slice", all("WATCHOS_DEPLOYMENT_TARGET = 26.0;" in s and "ARCHS = arm64;" in s for s in p.settings(w)))
    embeds = [p.o[k] for k in p.list(app, "buildPhases") if "PBXCopyFilesBuildPhase" in p.o[k] and "/Watch" in p.o[k]]
    ok(f"{which}: the app has it in its Watch folder", len(embeds) == 1 and "$(CONTENTS_FOLDER_PATH)/Watch" in embeds[0])
    ok(f"{which}: and waits for it", any(w in p.o[k] for k in p.list(app, "dependencies")))
    f = p.files(w); ok(f"{which}: its sources", all(any(x in y for y in f) for x in ("VultiWatchApp.swift", "CosignWatch.swift", "SystemLink.swift", "vulti_ffi.swift", "VultiBloodWatch.xcframework", "PrivacyInfo.xcprivacy", "core.json", "words")))
    ok(f"{which}: not the Rust core", not any("VultiFFI" in y for y in f))
    i = plistlib.load(open(d / which / "xcode/VultiWatch.plist", "rb")); ok(f"{which}: its companion", i["WKCompanionAppBundleIdentifier"] == id_)
print("check: faults", bad); sys.exit(bad > 0)
P
