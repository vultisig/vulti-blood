#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the iPhone app: another entry, and the toolkit of branch vulti/ui-ios.
# Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood that has PIN below, and BLOOD_STD_STORE.
# UI_TREE=FOLDER takes the toolkit from a checkout as it lies there, for whoever works on it. VB_LOOK: below.
set -eu
# vulti/ui-ios.
PIN=1137f818ee1494694910052c954876118d981875
# The patched compiler uses the rebased vulti/cloud-ios-0.0.25 toolkit.
# Explicit workspace selections retain precedence, including fixture builds.
if [ -z "${UI_REV:-}" ] && [ -z "${UI_TREE:-}" ] && command -v blood >/dev/null 2>&1; then
    case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
        'blood 0.0.25 '*) PIN=b403ece40dcfcee0b938836bec3e6ff00eafc53d ;;
        # One toolkit for every platform (vulti/ui-0.0.27).
        'blood 0.0.27 '*) PIN=cffac068afbd51520e9d6074653882e5aad1a80c ;;
    esac
fi
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# Select the host before changing the output folder. A working tree may
# have different package dependencies from the default iOS revision.
if [ -n "${UI_TREE:-}" ]; then
    UI_TREE=$(cd "$UI_TREE" && pwd)
    test -f "$UI_TREE/pkg/ui/ios/BloodView.m" || { echo "UI_TREE lacks BloodView.m" >&2; exit 1; }
    BLOOD_SRC=$UI_TREE
    UI_REV=HEAD
fi
: "${BLOOD_SRC:?a local copy of the fork}"
UI_REV=$(git -C "$BLOOD_SRC" rev-parse --verify "${UI_REV:-$PIN}^{commit}")
git -C "$BLOOD_SRC" cat-file -e "$UI_REV:pkg/ui/ios/BloodView.m" 2>/dev/null || {
    echo "UI_REV $UI_REV lacks BloodView.m" >&2
    exit 1
}
export BLOOD_SRC UI_REV
# The stand-ins of core/, not the Mac's: VB_FOR is what the app's own script asks.
# VB_LOOK can apply an optional
# palette patch to this workspace alone, with paths relative to the repository.
look=${VB_LOOK:-none}
mkdir -p "$to"
if [ "$look" = none ]; then set --; else sed 's#\([ab]\)/blood/ui_app/#\1/#' "$look" > "$to/look.patch"; set -- "$to/look.patch"; fi
# release/names.py applies the installed iOS identity to both workspaces.
patches=
if [ -n "${VB_APP_PATCHES:-}" ]; then patches=$VB_APP_PATCHES/[0-9]*-app-*.patch; fi
for p in $patches; do
    [ -f "$p" ] || continue
    sed 's#\([ab]\)/blood/ui_app/#\1/#' "$p" > "$to/$(basename "$p")"; set -- "$@" "$to/$(basename "$p")"
done
VB_FOR=ios "$root/blood/ui_app/workspace.sh" "$to" "$@"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then
    for package in ui color gpu motion; do
        [ -d "$to/pkg/$package" ] || continue
        rm -rf "$to/pkg/$package"
        cp -R "$UI_TREE/pkg/$package" "$to/pkg/$package"
    done
    # UI_TREE replaces the patched archive assembled by ui_app.
    if ! grep -q 'fn Cmds.tap_origin' "$to/pkg/ui/app.blood"; then
        patch -s -d "$to/pkg/ui" -p1 < "$root/blood/ui_app/origin.patch"
    fi
fi
# The system's text size grows the app's whole window (the AutoFill and share sheets are iOS's own controls, which follow it by themselves).
patch -s -d "$to" -p1 < "$here/text-size.patch"
python3 - "$to/app/package.blood" "$here/package.blood" <<'P'
import re, sys
had = open(sys.argv[1]).read(); mine = open(sys.argv[2]).read()
deps = "\n".join(l for l in had.splitlines() if l.strip().startswith("Dep {"))
symbols = re.search(r"symbols: \[(.*?)\]", had, re.S).group(1)
open(sys.argv[1], "w").write(mine.replace("@DEPS@", deps).replace("@SYMBOLS@", symbols))
P
# PDFKit returns UIImage here. AppKit's proposed-rectangle selector is NSImage only.
cp "$here/media_ios.blood" "$here/photos_ios.blood" "$here/activity_ios.blood" "$here/preview_ios.blood" "$here/documents_ios.blood" "$here/camera_ios.blood" "$here/scan_layer_ios.blood" "$here/reminder_ios.blood" "$here/allow_ios.blood" "$here/join_ios.blood" "$here/folder_ios.blood" "$here/pages_ios.blood" "$here/shown.blood" "$to/shell/ui_shell/"
python3 - "$to/shell/ui_shell" <<'PYMEDIA'
from pathlib import Path
import sys
folder = Path(sys.argv[1])
def replace(name, before, after):
    path = folder / name
    text = path.read_text()
    if text.count(before) != 1:
        raise SystemExit("Check the iOS PDF thumbnail binding in " + name)
    path.write_text(text.replace(before, after))
# The ObjC runtime exposes thread-local pool operations and process-wide
# selector and class lookups. The sealed pool stays local to one invocation.
replace("../../pkg/objc/objc.blood", "pub extern service Runtime {", "pub shareable extern service Runtime {")
# The serial worker owns each coordinator, block and pool it creates.
# Only stateless Foundation calls and block copy/release cross threads.
replace("../../pkg/objc/block.blood", "pub extern service BlockSys {", "pub shareable extern service BlockSys {")
replace("kept.blood", "extern service Kit {", "pub shareable extern service Kit {")
replace("listed.blood", "extern service Kit {", "pub shareable extern service Kit {")
for service in ("Cg", "Vn", "Pdf"):
    replace("picture.blood", "extern service " + service + " {", "pub shareable extern service " + service + " {")
replace("picture.blood", '@objc("CGImageForProposedRect:context:hints:") priv fn image(i: ui_shell.cf.Ref, within: Option<ui_shell.cf.Ref>, context: Option<ui_shell.cf.Ref>, hints: Option<ui_shell.cf.Ref>)', '@objc("CGImage") priv fn image(i: ui_shell.cf.Ref)')
replace("picture.blood", 'Pdf.image(small, .None, .None, .None)', 'Pdf.image(small)')
replace("picture.blood", "macOS may make it for a screen with twice the pixels.", "UIKit may return a thumbnail at three times the point size.")
replace("picture.blood", 'flat(i, side * 2)?', 'flat(i, side * 3)?')
replace("package.blood", '"CGImageForProposedRect:context:hints:",', '"CGImageForProposedRect:context:hints:", "CGImage",')
# The default iPhone video input is rear-facing.
replace("camera.blood", "Av.mirror(c, true)", "Av.mirror(c, false)")
import re
# Darwin also selects macos functions on the phone. Exported callbacks
# become linker roots even when their AppKit callers are unreachable: what
# AppKit alone calls goes, whole. Without its `@c_fn` it would be a function
# that nobody calls and that a check of the package refuses.
gone = 0
for path in folder.glob("*.blood"):
    trimmed, n = re.subn(r'^(?:///.*\n)*@target\(os: "macos"\)\n@c_fn\("ui_shell_(?!(?:one_file|the_file|picked|frame|nothing|fetch_data|fetch_done|fetch_moved|fetch_over)")[a-z_]+"\)\npub fn (?:.*\}\n|(?:.*[^}\n])\n(?:(?: .*)?\n)*\}\n)', '', path.read_text(), flags=re.M)
    gone += n
    if n: path.write_text(trimmed)
if gone != 16:
    raise SystemExit("Review the Mac's callbacks: " + str(gone))
roots = [name for path in folder.glob("*.blood")
         for name in re.findall(r'^@c_fn\("([^"]+)"\)', path.read_text(), re.M)]
if sorted(roots) != ["ui_shell_fetch_data", "ui_shell_fetch_done", "ui_shell_fetch_moved", "ui_shell_fetch_over", "ui_shell_frame", "ui_shell_nothing", "ui_shell_one_file", "ui_shell_picked", "ui_shell_the_file", "vulti_ios_document_cancel", "vulti_ios_download", "vulti_ios_scan_start", "vulti_ios_scan_stop"]:
    raise SystemExit("Review iOS callback roots " + str(roots))
# UIKit and AppKit pass identical data-source arguments under different names.
replace("show.blood", "numberOfPreviewItemsInPreviewPanel:", "numberOfPreviewItemsInPreviewController:")
replace("show.blood", "previewPanel:previewItemAtIndex:", "previewController:previewItemAtIndex:")
# Keep the imported Objective-C selectors local to this phone workspace.
selectors = [
    "vbScannerMode:",
    "getCredentialIdentityStoreStateWithCompletion:", 
    "sharedApplication", "applicationState",
    "alloc", "initWithSSID:", "initWithSSID:passphrase:isWEP:", "setJoinOnce:", "sharedManager", "applyConfiguration:completionHandler:", "localizedDescription",
    "vulti_ios_download",
    "UIImagePickerController", "isSourceTypeAvailable:", "setSourceType:", "setModalPresentationStyle:",
    "imagePickerControllerDidCancel:", "imagePickerController:didFinishPickingMediaWithInfo:",
    "initWithObject:", "objectForKey:", "UIImage",
    "isFileURL", "hasDirectoryPath",
    "layer", "addSublayer:", "removeFromSuperlayer", "setFrame:", "setMasksToBounds:", "setCornerRadius:", "setHidden:",
    "CALayer", "UIColor", "blackColor", "CGColor", "setBackgroundColor:", "setOpacity:", "mask", "setMask:",
    "CATransaction", "begin", "setDisableActions:", "commit",
    "vulti_ios_scan_start", "vulti_ios_scan_stop",
    "UIDocumentPickerViewController", "initForOpeningContentTypes:asCopy:", "initForExportingURLs:asCopy:", "vulti_ios_document_cancel",
    "NSFileAccessIntent", "NSOperationQueue", "readingIntentWithURL:options:",
    "coordinateAccessWithIntents:queue:byAccessor:", "URL",
    "QLPreviewController", "defaultManager", "temporaryDirectory",
    "initWithActivityItems:applicationActivities:", "initWithActivityItemsConfiguration:",
    "initWithItemProviders:", "popoverPresentationController", "setSourceView:",
    "setSourceRect:", "setCompletionWithItemsHandler:",
    "windows", "rootViewController", "viewIfLoaded", "away",
    "presentingViewController", "vulti_ios_show", "vulti_ios_came", "vulti_ios_free", "vulti_ios_put_away",
    "dismissViewControllerAnimated:completion:", "setModalInPresentation:", "length"
]
manifest = (folder / "package.blood").read_text()
extra = ''.join('"' + s + '", ' for s in selectors if '"' + s + '"' not in manifest)
replace("package.blood", 'symbols: [', 'symbols: [' + extra)
PYMEDIA
# Use Apple's DNS-SD implementation for local discovery on iOS.
cp "$root/blood/ui_app/on_mac/open_road.blood" "$root/blood/ui_app/on_mac/echo.blood" "$to/app/core/"
cp "$here/this_os.blood" "$to/app/core/"     # whose words and steps the screens say (blood/ui_app/core/os.blood)
cp "$here/entry.blood" "$to/app/main.blood"; rm -f "$to/app/core/real_app.blood" "$to/app/core/by_words.blood" "$to/app/core/watched.blood"     # what only the window's loop calls
rm -rf "$to/app/tests"     # they ask for the desktop's main.blood, and run with it
cp "$here/hold.blood" "$here/pinch.blood" "$here/frame_clock.blood" "$here/save_stage.blood" "$here/picker.blood" "$here/picker_tickets.blood" "$here/selection.blood" "$here/media_queue.blood" "$here/idle.blood" "$here/format.blood" "$here/links.blood" "$here/watch_out.blood" "$here"/*_tests.blood "$here/phone_walk.blood" "$to/app/"
# Apple judges a relay here, and nobody in Apple's place (decisions 29 and 33). An iPhone is a macOS to Blood, but tells no roots: `Trust.System`, which
# counts where a program provides nothing, would go by the built-in ones. Here it refuses every relay, tailcat's and iroh's.
python3 - "$to/blood/net/libtailcat/direct.blood" "$to/app/main.blood" <<'PYJUDGE'
import sys
from pathlib import Path
f = Path(sys.argv[1]); t = f.read_text(); old = "    fn who() -> Who { .System }\n"
if t.count(old) != 1: sys.exit("workspace: libtailcat's Trust.System is not as it was")
f.write_text(t.replace(old, "    fn who() -> Who { .Nobody }\n"))
# `Trust.Here`, a Mac's, and `Trust.Wide` are the same with more told: both refuse here.
f = f.with_name("interfaces.blood"); t = f.read_text()
if t.count(old) != 2: sys.exit("workspace: libtailcat's Trust.Here and Trust.Wide are not as they were")
f.write_text(t.replace(old, "    fn who() -> Who { .Nobody }\n"))
for one in ("Trust.System", "Trust.Here", "Trust.Wide"):
    if one in Path(sys.argv[2]).read_text(): sys.exit(f"workspace: the iPhone's entry goes by {one} and not by Apple")
PYJUDGE
if [ "${VB_ENCLAVE:-0}" = 1 ]; then
    python3 "$here/enclave.py" "$to"
    sh "$here/check-device.sh" "$to"
fi
