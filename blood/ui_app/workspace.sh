#!/bin/sh
# A workspace of the app, upstream's `ui` and the Blood core, side by side.
#   BLOOD_SRC=<clone of github.com/vultisig/blood, branch vulti/ui-all> workspace.sh <folder> [patch ...]
# <folder>/app is one package: the core as mac/blood-ffi/build.sh puts it together
# (gather.py), its functions (mac/blood-ffi/*.blood, called here as Blood, with no C
# between), and this folder's screens. The core comes from the commit VB_REV (default
# HEAD); this folder and i18n's words as they are here. A patch, applied to <folder>/app
# with -p1, is for the broken copies of the tests alone. Nothing is downloaded.
set -eu
# Changes in what is taken from the commit would not be in the workspace, and a run of it would be told as a run of them: it stops. VB_REV=HEAD: the commit is meant.
committed() { # PATH ...
    [ -z "${VB_REV:-}" ] || return 0
    set -- "$(git -C "$root" status --porcelain -- "$@")"
    [ -z "$1" ] || { printf 'workspace: these are taken from the commit, and are not committed:\n%s\nCommit them, or say VB_REV=HEAD for the commit without them.\n' "$1" >&2; exit 2; }
}
here=$(cd "$(dirname "$0")" && pwd)
# Legacy UI pin. Use the std store matching the active compiler.
PIN=e83a66ea0eaf7f01b1d46e62380453bf30aa2dd6
# The patched compiler uses the rebased vulti/cloud-ui-0.0.25 toolkit.
# Explicit workspace selections retain precedence, including fixture builds.
if [ -z "${UI_REV:-}" ] && command -v blood >/dev/null 2>&1; then
    case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
        'blood 0.0.25 '*) PIN=f29d7ce10d9bfa9df351ee7762d5e2be4026b838
            # LLVM 19 cannot select scalar half comparisons for WebAssembly.
            # The web pin compares stroke ink using its binary16 representation.
            if [ "${VB_FOR:-}" = web ]; then PIN=d72370d7309c04b6323f345bdbed611d1b1b61e3; fi
            ;;
        # One toolkit for every platform (vulti/ui-0.0.27).
        'blood 0.0.27 '*) PIN=cffac068afbd51520e9d6074653882e5aad1a80c ;;
    esac
fi
: "${BLOOD_SRC:?a clone of vultisig/blood with the selected UI commit}"
: "${BLOOD_STD_STORE:?the std store of the pinned compiler: blood build --std-store <folder>, in the tree of BLOOD_COMPILER (release/pins), not in that of the toolkit, whose std is older}"
to=${1:?the folder to make}; shift
root=$(git -C "$here" rev-parse --show-toplevel)
vb_root=$root; . "$root/release/lib.sh"; vb_clean
rev=$(git -C "$root" rev-parse "${VB_REV:-HEAD}")
ui_rev=$(git -C "$BLOOD_SRC" rev-parse --verify "${UI_REV:-$PIN}^{commit}")
mkdir -p "$to"; to=$(cd "$to" && pwd)
rm -rf "$to/pkg" "$to/app" "$to/ports" "$to/shell" "$to/blood"
mkdir -p "$to/ports" "$to/app/mac"
git -C "$BLOOD_SRC" archive "$ui_rev" pkg/abi pkg/ui pkg/verify pkg/image pkg/objc pkg/cbor | tar -xf - -C "$to"
# Backport editor-only Tab navigation from vultisig/blood cf3bd4f7 for the
# legacy pin. The newer toolkit and explicit custom revisions stay untouched.
if [ "$ui_rev" = e83a66ea0eaf7f01b1d46e62380453bf30aa2dd6 ]; then
    patch -s -d "$to" -p1 < "$here/field-tabs.patch"
fi
# The shared phone alert tests simulate the keyboard inset on desktop too.
# Backport View.within from the iOS toolkit b403ece4 only where it is missing.
if [ -f "$here/tests/phone_alert_input_tests.blood" ] && ! grep -q 'fn View.within<' "$to/pkg/ui/view.blood"; then
    cat >> "$to/pkg/ui/view.blood" <<'BLOOD'

@budget(max_heap_allocs: 0)
pub fn View.within<Msg>(mut v: ui.View<Msg>, size: ui.Size) { v.vw = size.w; v.vh = size.h }
BLOOD
fi
# Keep the pointer origin in the command sink, including a field's Focus message.
if ! grep -q 'fn Cmds.tap_origin' "$to/pkg/ui/app.blood"; then
    patch -s -d "$to/pkg/ui" -p1 < "$here/origin.patch"
fi
# A short text is wiped with its field (the fork's be8fc4e4c, which a later toolkit has itself). The patch goes on whole and without fuzz, or there is
# no workspace. The second patch is the first with the lines around it as the 0.0.27 toolkits have them.
if ! grep -q 'fn own_text(' "$to/pkg/ui/step.blood"; then
    short=$here/short-texts.patch
    patch -s -F0 --dry-run -d "$to" -p1 < "$short" > /dev/null 2>&1 || short=$here/short-texts-27.patch
    patch -s -F0 -d "$to" -p1 < "$short" || { echo "workspace: the toolkit at $ui_rev does not take $short" >&2; exit 1; }
fi
# The 0.0.25 toolkit split these packages out of ui. Use the selected
# manifest so the old and new pins cannot silently mix their dependencies.
ui_deps=
for dep in color gpu motion; do
    if grep -Fq "Dep { name: \"$dep\"" "$to/pkg/ui/package.blood"; then
        git -C "$BLOOD_SRC" archive "$ui_rev" "pkg/$dep" | tar -xf - -C "$to"
        test -f "$to/pkg/$dep/package.blood"
        ui_deps="$ui_deps\"pkg/$dep\", "
    fi
done
# The same ports as mac/blood-ffi/build.sh.
modules="genpass totp usage health psl sites item idscan list_model password_import login_page
    shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device"
files="blob/blob blob/cryp xchacha/xchacha vaults/vaults vaults/text vaults/tables vaults/cryp vaults/base32"
core="$(for m in $modules; do echo blood/$m; done; for f in $files; do echo blood/$f.blood; done)"
committed $core
git -C "$root" archive "$rev" $core | tar -xf - -C "$to/ports"
find "$to/ports" \( -name '*_tests.blood' -o -name package.blood -o -name 'seam*.blood' -o -name '*_seam.blood' \) -exec rm {} +
python3 "$root/mac/blood-ffi/gather.py" "$to/ports/blood" "$to/app" --app
cp "$root"/mac/blood-ffi/*.blood "$to/app/mac/"
# They name those copies too.
sed -i.was -e 's/\([^a-z_.]\)item\.text\./\1vault.text./g' "$to"/app/mac/*.blood; rm "$to"/app/mac/*.was
python3 "$here/direct.py" "$to/app/mac"
(cd "$here" && find . -name '*.blood' ! -path './on_mac/*' ! -path './in_release/*' ! -path './on_27/*' | tar -cf - -T -) | tar -xf - -C "$to/app"
# The engine for a watch, and the side of the device that helps to add one.
for f in wrist helper; do cp "$here/../watch_phone/$f.blood" "$to/app/core/watch_$f.blood"; done
# What only a newer compiler has.
case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in 'blood 0.0.2'[3-6]' '*) ;; *) cp "$here"/on_27/*.blood "$to/app/core/"; python3 "$here/on_27/lists.py" "$to/app" ;; esac
# The page "Open-source components" says what this app holds, not what another does (checks/notices/parts.txt).
case ${VB_FOR:-$(uname -s)} in
    macos|Darwin) python3 "$here/components.py" --for mac "$to/app/core/components.blood" ;;
    ios) python3 "$here/components.py" --for ios "$to/app/core/components.blood" ;;
    web) python3 "$here/components.py" --for wasm "$to/app/core/components.blood" ;;
    android|linux|windows) python3 "$here/components.py" --for "$VB_FOR" "$to/app/core/components.blood" >&2 ;;
esac
# What only a Mac can link, in the place of its stand-in. VB_FOR=macos on another system: to compile it alone.
case ${VB_FOR:-$(uname -s)} in macos|Darwin) cp "$here"/on_mac/*.blood "$to/app/core/" ;; esac
# Both Apple hosts use Blood's Objective-C bindings. Leave other assemblies alone.
case ${VB_FOR:-$(uname -s)} in macos|Darwin|ios)
    cp "$here/on_mac/native_bar.blood" "$to/app/core/"
    mkdir -p "$to/apple_glass"
    cp "$here"/../apple_glass/*.blood "$to/apple_glass/"
    ui_deps="$ui_deps\"apple_glass\", "
    sed -i.was '/^    deps: \[$/a\
        Dep { name: "apple_glass", allow_ffi: true }\
        Dep { name: "objc", allow_ffi: true }
' "$to/app/package.blood"
    rm "$to/app/package.blood.was"
    ;;
esac
# The Mac's services: a package of its own, with the helpers' door in it. What macOS calls back in it (`@c_fn`) is a
# root of any program that has the package: here each is said to be for a Mac alone, or nothing builds on Linux.
mkdir -p "$to/shell"
cp -R "$here/../ui_shell" "$to/shell/"
# The device keys, over CryptoKit in one Swift file (decision 36), and what another app exports, in another (rows 116 and 118), which only a Mac can compile and link. Without its probe, whose main would be a second one.
cp -R "$here/../ui_keys" "$to/shell/"; rm -f "$to/shell/ui_keys/main.blood"
sed -i.was '/^    entry: "ui_keys.main"$/d' "$to/shell/ui_keys/package.blood"; rm "$to/shell/ui_keys/package.blood.was"
if [ "$(uname -s)" = Darwin ]; then
    mkdir -p "$to/shell/ui_keys/vendor/lib"
    # One module, one object: the exports' class is found by its name alone, and an archive gives only the objects that something asks for.
    xcrun swiftc -swift-version 5 -O -wmo -parse-as-library -target arm64-apple-macos15.0 -sdk "$(xcrun --show-sdk-path)" -module-name VultiKeys \
        -emit-library -static "$root/mac/ui-shell/keys/DeviceKeys.swift" "$root/mac/ui-shell/keys/Exchange.swift" -o "$to/shell/ui_keys/vendor/lib/libvulti_keys.a"
    # The tests' driver, for every program that does not say it wants none (on_mac/by_words.blood).
    xcrun clang -Oz -target arm64-apple-macos15.0 -c "$root/mac/ui-shell/keys/driver.c" -o "$to/driver.o"
    xcrun ar rs "$to/shell/ui_keys/vendor/lib/libvulti_keys.a" "$to/driver.o" 2> /dev/null; rm "$to/driver.o"
fi
python3 - "$to/shell/ui_shell" <<'P'
import re, sys
from pathlib import Path
# The probe of these services is a program of its own (blood/ui_shell/main.blood). Its `main` goes, as ui_keys' does: in this program it would be a function
# that nobody calls, and 0.0.27 refuses one that opens std.Unsafe.
for name, cut in (("main.blood", r"(?ms)^pub fn main\(\).*?^}\n"), ("package.blood", r'(?m)^    entry: "ui_shell\.main"\n')):
    f = Path(sys.argv[1], name); t, n = re.subn(cut, "", f.read_text())
    if n != 1: sys.exit("workspace: the services' probe is not as it was: " + name)
    f.write_text(t)
for f in Path(sys.argv[1]).glob("*.blood"):
    t = f.read_text()
    n = re.sub(r'(?m)^(?<!@target\(os: "macos"\)\n)@c_fn\(', '@target(os: "macos")\n@c_fn(', t)
    if n != t: f.write_text(n)
P
# The network (reports/net/for-the-app.md): packages of their own. `xchacha` is one of them, and the core uses that one: two of a
# name in one workspace are refused.
net="tls secure relaymap tcaddr nacl disco derp wireguard tcp6 tailcat libtailcat bonjour nearby nearby_apple here road ways"
rm -rf "$to/blood"
nets="blood/xchacha blood/mlkem blood/pkg_zxing $(for n in $net; do echo blood/net/$n; done) $(for n in relay link node stream quic app; do echo blood/net/iroh/$n; done)"
committed $nets
git -C "$root" archive "$rev" $nets | tar -xf - -C "$to"
# The tests of its QUIC want a package that is not here, and blood/net/iroh has them run.
find "$to/blood/net/iroh" -name '*_tests.blood' -exec rm {} +
sed -i.was '/test_caps/d; /test_deps/d' "$to/blood/net/iroh/quic/package.blood"; rm "$to/blood/net/iroh/quic/package.blood.was"
# Their calls for C and for the harnesses are not wanted here: with the toolkit in the program each would be a root of it, and ask for C.
find "$to/blood" -name '*.blood' -exec sed -i.was '/^@export(/d' {} + ; find "$to/blood" -name '*.was' -exec rm {} +
cmp "$to/app/xchacha/xchacha.blood" "$to/blood/xchacha/xchacha.blood"
rm -rf "$to/app/xchacha"
# Upstream's `cbor` from beside the toolkit, the same files, so that nothing is fetched and no lock is needed.
sed -i.was 's/name: "cbor", source: .Blood/name: "cbor"/' "$to/blood/net/tcaddr/package.blood"; rm "$to/blood/net/tcaddr/package.blood.was"
# The rules of the agent's tools, without the seam of their harness.
for h in agent; do
    mkdir -p "$to/app/$h"
    (cd "$here/../helpers/$h" && ls *.blood | grep -v -e seam -e _tests -e '^package' | xargs tar -cf -) | tar -xf - -C "$to/app/$h"
done
# Its reader of JSON is the one that all of them have here (gather.py --app).
rm "$to/app/agent/sjson.blood"; sed -i.was -e 's/agent\.sjson/sjson/g' -e 's/\([^A-Za-z_.]\)sjson\([.]\)/\1key_shares.sjson\2/g' -e 's/^namespace sjson$/namespace key_shares.sjson/' "$to"/app/agent/*.blood; rm "$to"/app/agent/*.was
for p in "$@"; do patch -s -d "$to/app" -p1 < "$p"; done
# The build switch (release/lib.sh): VB_KIND=release lays in_release's files over the app's, as on_mac's are laid for a Mac, and takes the app's names
# from the environment. Every platform's workspace begins here, so every platform has it. The version, from release/version, in both kinds.
if vb_release; then
    cp "$here"/in_release/*.blood "$to/app/core/"
    # The toolkit's C and Objective-C without the switches of its tests. Linux and Windows say it to their C compiler (release/linux.sh, windows/pkg/toolchain/cc.sh).
    case ${VB_FOR:-$(uname -s)} in macos|Darwin) sh "$to/pkg/ui/release.sh" set "$to/pkg/ui" ;; esac
    # Nothing that the runtime or the toolkit would take from the environment. The phones have a package file of their own, and put it in there.
    cp "$here/in_release/no_switches.c" "$to/app/"
    case ${VB_FOR:-$(uname -s)} in ios|android) ;; *)
        sed -i.was 's/^    ffi: Ffi { symbols: \[/    ffi: Ffi { common: Link { c_sources: ["no_switches.c"] }, symbols: [/' "$to/app/package.blood"; rm "$to/app/package.blood.was"
        grep -q '"no_switches.c"' "$to/app/package.blood" || vb_die "package.blood is not as expected" ;;
    esac
fi
# VB_LOOKS=1: a phone's test build that looks for news while it is out of sight, to measure what that takes of the battery (reports/net/phone-away.md).
if [ "${VB_LOOKS:-}" = 1 ]; then
    vb_release && vb_die "VB_LOOKS is for a measurement: a release build has it once it is decided"
    sed -i.was 's/^pub const LOOKS: bool = false$/pub const LOOKS: bool = true/' "$to/app/core/build_kind.blood"; rm "$to/app/core/build_kind.blood.was"
    grep -q '^pub const LOOKS: bool = true$' "$to/app/core/build_kind.blood" || vb_die "build_kind.blood is not as expected"
fi
! vb_release || vb_unread_off "$to/app/core/build_kind.blood"
python3 "$root/release/names.py" "$to/app"
echo "$VB_KIND" > "$to/kind"
# What it was made for: release/names.py --check holds the names in it against this and the kind.
echo "${VB_FOR:-$(uname -s)}" > "$to/for"
# Whether it was made, on purpose, with the installed app's names though it is a test build (VB_OVER_INSTALLED=yes; release/names.py).
echo "${VB_OVER_INSTALLED:-no}" > "$to/over-installed"
# Which trial set a test build was made as (VB_TRIAL: screens, or try for a build a person installs beside the installed app; release/names.py).
echo "${VB_TRIAL:-screens}" > "$to/trial"
# Whether this release build is the dry run under the rehearsal's names (VB_DRY_RUN=yes; release/names.py).
echo "${VB_DRY_RUN:-no}" > "$to/dry-run"
# One small sort in the place of std's, which is made anew for each of the app's 125 calls: half a megabyte.
python3 "$here/tidy.py" "$to/app"
if grep -q 'fn dispatch_enqueue<' "$to/pkg/ui/step.blood"; then
    find "$to/app" -name '*.blood' -exec sed -i.was -f "$here/names-27.sed" {} +
    find "$to/app" -name '*.was' -exec rm {} +
    sed -i.was 's/^        Dep { name: "ui.tokens" }$/&\
        Dep { name: "ui.doc" }/' "$to/app/package.blood"; rm "$to/app/package.blood.was"
fi
echo 'Workspace { members: ['"${ui_deps}"'"pkg/abi", "pkg/verify", "pkg/image", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/objc", "pkg/cbor", "shell/ui_shell", "shell/ui_keys", "blood/xchacha", "blood/mlkem", "blood/pkg_zxing", "blood/net/*", "blood/net/iroh/*", "app"] }' > "$to/workspace.blood"
