#!/bin/sh
# Makes "Vulti Blood.app" round a program that Blood built, without Xcode's Swift targets: folders, Info.plist,
# entitlements, resources, signatures from the inside out, and a check of what came out.
#
#   mac/ui-shell/bundle.sh --exe PROGRAM --out FOLDER [options]
#     --name NAME          "Vulti Blood"; the app is FOLDER/NAME.app
#     --id ID              org.vulti.blood
#     --screens            **for the app of blood/ui_app, always**: its own name and id (blood/ui_app/core/own_name.blood); it starts in no other bundle
#     --driver             with --screens PROGRAM has to be the one that ships (app.sh): one with the tests' driver in it is refused. This takes that one too, for a test
#     --version V --build N   release/version's in a release build, else 26.6 and 1
#     --helper FILE        a program for Contents/MacOS (vulti-mcp, vulti-native-host); may be given again
#     --words FOLDER       i18n/words, packed into Resources/words.pack (blood/i18n/pack.py), with en.json as it is; --core FILE is taken and not copied: nothing reads it
#     --extension FOLDER   the browser extension, blood/ext/browser: the copy gets the experiment's own key, name and host
#     --icon FILE.icns
#     --library FILE       a library of the bundle's own, for Contents/Frameworks: the app and AutoFill in one (mac/ext/one); again
#     --plugin X.appex     a finished extension for Contents/PlugIns, signed already with its own entitlements; again
#     --team TEAM          the prefix of the app and keychain groups: release/names.py's TEAM (the lab's; in a release build VULTI_TEAM, and no other)
#     --sign IDENTITY      a certificate's hash or name; "-" signs for this Mac only (the default)
#     --profile FILE       a provisioning profile for ID. Only with it does the app get its keychain group and AutoFill
#     --entitlements FILE  the whole entitlements, with what only a profile allows, for whoever signs the finished bundle later (release/mac-sign.sh)
#     --links              the app claims otpauth: links, as the released app does: **on the owner's word alone**
#     --no-files           with --screens "Open With" and the Dock offer files to the app, as the released app's (the owner, decision 44): this leaves that out.
#     --exports            the app takes what another exports: Passwords > Export to app (NSUserActivityTypes). It then stands in the person's list there,
#                          so for the owner's bundle alone, and it needs a --plugin made with --exports too. Never for a probe
#     --files              the same for an app that is made without --screens; never for a probe
#     --no-sign            leave it unsigned: all that a machine other than a Mac can do
# It installs nothing, registers nothing with Launch Services, asks Apple for nothing, and refuses the real app's names.
# VULTI_SECURE_TIMESTAMP=1 asks Apple's timestamp service when signing for Developer ID.
set -eu
timestamp=--timestamp=none
if [ "${VULTI_SECURE_TIMESTAMP:-0}" = 1 ]; then timestamp=--timestamp; fi
die() { echo "bundle: $*" >&2; exit 1; }
name="Vulti Blood"; id=org.vulti.blood; version=26.6; build=1; sign=-; dosign=1; claim=0; exports=; files=; screens=0; driver=0
exe= out= words= core= extension= icon= profile= entfile=
vb_root=$(cd "$(dirname "$0")/../.." && pwd); . "$vb_root/release/lib.sh"
team=$("$(dirname "$0")/own-name.sh" TEAM) || exit 1
! vb_release || { version=$VB_VERSION build=$VB_BUILD; }
lists=$(mktemp -d); trap 'rm -rf "$lists"' EXIT; : > "$lists/helpers"; : > "$lists/plugins"; : > "$lists/libraries"
while [ $# -gt 0 ]; do
    case "$1" in
        --no-sign) dosign=0; shift; continue ;;
        --links) claim=1; shift; continue ;;
        --exports) exports=1; shift; continue ;;
        --files) files=1; shift; continue ;;
        --no-files) files=0; shift; continue ;;
        --driver) driver=1; shift; continue ;;
        --screens) screens=1; name=$("$(dirname "$0")/own-name.sh" NAME); id=$("$(dirname "$0")/own-name.sh" ID); shift; continue ;;
        --exe|--out|--name|--id|--version|--build|--helper|--words|--core|--extension|--icon|--plugin|--library|--team|--sign|--profile|--entitlements) [ $# -ge 2 ] || die "$1 needs a value" ;;
        *) die "unknown option $1" ;;
    esac
    case "$1" in
        --exe) exe=$2 ;; --out) out=$2 ;; --name) name=$2 ;; --id) id=$2 ;; --version) version=$2 ;; --build) build=$2 ;;
        --words) words=$2 ;; --core) core=$2 ;; --extension) extension=$2 ;; --icon) icon=$2 ;; --team) team=$2 ;;
        --sign) sign=$2 ;; --profile) profile=$2 ;; --entitlements) entfile=$2 ;;
        --helper) echo "$2" >> "$lists/helpers" ;; --plugin) echo "$2" >> "$lists/plugins" ;; --library) echo "$2" >> "$lists/libraries" ;;
    esac
    shift 2
done
here=$(cd "$(dirname "$0")" && pwd)
[ -f "$exe" ] || die "--exe: no such program"
if [ $screens = 1 ] && [ $driver = 0 ]; then
    while read -r f; do [ -z "$f" ] || ! LC_ALL=C grep -qa "walk FOLDER SCRIPT" "$f" || die "$f has the tests' driver in it: app.sh makes the one that ships (or say --driver)"; done <<X
$exe
$(cat "$lists/libraries")
X
fi
[ -n "$out" ] || die "--out is needed"
# The experiment's identity only (reports/handoff/mac/APP-IDENTITY.md). In a release build the names are release/names.py's, which has refused a lab's, and the
# released app's without REPLACES_RELEASED=yes.
if vb_release; then
    [ $screens = 1 ] && [ $driver = 0 ] || die "a release build is of the app of the screens, without the driver"
    [ "$team" = "$("$(dirname "$0")/own-name.sh" TEAM)" ] && [ "$version $build" = "$VB_VERSION $VB_BUILD" ] || die "a release build's team is VULTI_TEAM, and its version release/version's"
else
    case "$id" in org.vulti.blood|org.vulti.blood.*) ;; *) die "id $id is not the experiment's" ;; esac
    case "$name" in "Vulti Blood"|"Vulti Blood "*|"Vulti Upgrade Test") ;; *) die "the name must begin with Vulti Blood" ;; esac
    [ "$team" != 5BP27CHH4Y ] || die "that is the real app's team"
fi
case "$name$version$build$team" in *[!A-Za-z0-9.\ ]*) die "a name, version or team has a character that is not allowed" ;; esac
elsewhere() { case "$1/" in /Applications/*|"${HOME:-/nowhere}/Applications/"*) die "not in an Applications folder" ;; esac; }
elsewhere "$out"; mkdir -p "$out"; out=$(cd "$out" && pwd -P); elsewhere "$out"
[ $dosign = 0 ] || [ "$(uname -s)" = Darwin ] || die "signing needs a Mac: use --no-sign"
[ -z "$profile" ] || [ "$sign" != - ] || die "a profile needs --sign with the certificate it names"
app="$out/$name.app"; bin=vulti-blood
if [ -e "$app" ]; then
    # Only one of our own making is replaced.
    grep -q "<string>$id</string>" "$app/Contents/Info.plist" 2>/dev/null || die "$app is there and is not $id"
    rm -rf "$app"
fi
c="$app/Contents"; mkdir -p "$c/MacOS" "$c/Resources"
cp "$exe" "$c/MacOS/$bin"; chmod 755 "$c/MacOS/$bin"
# English reads its plurals from its own small file: the whole pack would make its start slower.
[ -z "$words" ] || { python3 "$here/../../blood/i18n/pack.py" "$words" "$c/Resources/words.pack"; mkdir -p "$c/Resources/words"; cp "$words/en.json" "$c/Resources/words/"; }
# Whose work is in it, as the app's page "Open-source components" says it (checks/notices/parts.txt).
python3 "$here/../../checks/notices/parts.py" put mac "$c/Resources/Notices"
[ -z "$extension" ] || python3 "$here/extension/own.py" make "$extension" "$c/Resources/BrowserExtension"
iconkey=
# Under the released name the released app's gold one, which is a picture and no .icon (release/look.py).
if [ "$screens" = 1 ] && [ -z "$icon" ] && [ "$(python3 "$here/../../release/look.py" --say)" = gold ]; then icon=$(python3 "$here/../../release/look.py" file mac/ui-shell/LabRed.icns); fi
if [ "$screens" = 1 ] && [ -z "$icon" ] && [ -d "$here/AppIcon.icon" ] && [ "$(uname -s)" = Darwin ]; then
    xcrun actool "$here/AppIcon.icon" --compile "$c/Resources" --app-icon AppIcon --target-device mac --minimum-deployment-target 15.0 --platform macosx --output-partial-info-plist "$lists/icon.plist" --include-all-app-icons
    iconkey="<key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundleIconName</key><string>AppIcon</string>"
elif [ -n "$icon" ]; then cp "$icon" "$c/Resources/AppIcon.icns"; iconkey="<key>CFBundleIconFile</key><string>AppIcon</string>"; fi
while read -r h; do cp "$h" "$c/MacOS/"; chmod 755 "$c/MacOS/$(basename "$h")"; done < "$lists/helpers"
while read -r l; do mkdir -p "$c/Frameworks"; cp "$l" "$c/Frameworks/"; done < "$lists/libraries"
while read -r p; do mkdir -p "$c/PlugIns"; cp -R "$p" "$c/PlugIns/"; done < "$lists/plugins"
group=$team.$("$here/own-name.sh" SHARED)
# New items without a named group go into the first. The released app has the one group (apple/Mac/Vulti.entitlements), so a build in its place has the one, and its rehearsal:
# the two whose key service is not their id. Vulti Blood's own items lie in <team>.<id>.
kgroups="<string>$group</string>"; [ "$("$here/own-name.sh" KEYS)" != "$id" ] || kgroups="<string>$team.$id</string>$kgroups"
if [ $screens = 1 ]; then
    [ "$name" = "$("$here/own-name.sh" NAME)" ] && [ "$id" = "$("$here/own-name.sh" ID)" ] || die "--screens says the name and the id: give neither"
    # A helper made for another folder would talk to another app.
    while read -r h; do LC_ALL=C grep -qaF "$name" "$h" || { rm -rf "$app"; die "$(basename "$h") is for another folder: helpers.sh --folder \"$name\""; }; done < "$lists/helpers"
fi

# Lab and builds with --links register setup links. With that registration, otpauth: links open the app, and macOS lists it under "Set Up Codes In" (apple/Mac/Info.plist:77-89 at 3f6bfc16). The released app
# claims the scheme too, and macOS may hand its links to whichever was opened last: so generic builds need --links. Never a probe, which does nothing with one.
links=
if [ "$id" = org.vulti.blood.lab ] && [ "$screens" = 1 ]; then claim=1; fi
if [ $claim = 1 ]; then
    case "$id" in org.vulti.blood|org.vulti.blood.lab) ;; *) { vb_release && vb_replaces; } || die "no code registration for probes" ;; esac
fi
[ $claim = 0 ] || links='<key>CFBundleURLTypes</key>
    <array><dict><key>CFBundleTypeRole</key><string>Editor</string><key>CFBundleURLName</key><string>'"$id"'.otpauth</string><key>CFBundleURLSchemes</key><array><string>otpauth</string></array></dict></array>'

# With --screens or --files, the document types of the released app (apple/Mac/Info.plist:9-54 at 3f6bfc16), each as an alternate: macOS then lists the app under "Open With"
# and its Dock icon takes files. An alternate gives way to every program that owns a type, but a file that no other program opens may then open here
# by a double click, and the app stands in the person's menus beside the released one.
capture=$(python3 "$here/../../release/names.py" --say CAPTURE)      # said in the bundle; the program has it compiled in
activity=
[ -z "$exports" ] || case "$id" in *.probe|*.probe.*) die "--exports is for the app, not a probe" ;; *) activity='<key>NSUserActivityTypes</key><array><string>ASCredentialExchangeActivity</string></array>' ;; esac
types=
[ -n "$files" ] || files=$screens
[ $files = 0 ] || case "$id" in *.probe|*.probe.*) die "--files is for the app, not a probe" ;; esac
kinds() { printf '<dict><key>CFBundleTypeName</key><string>%s</string><key>CFBundleTypeRole</key><string>Viewer</string><key>LSHandlerRank</key><string>Alternate</string><key>LSItemContentTypes</key><array>' "$1"
    shift; for t in "$@"; do printf '<string>%s</string>' "$t"; done; printf '</array></dict>'; }
[ $files = 0 ] || types="<key>CFBundleDocumentTypes</key>
    <array>$(kinds File public.image public.audiovisual-content public.text public.archive com.adobe.pdf public.composite-content public.spreadsheet public.presentation \
        public.font public.executable public.disk-image public.database public.calendar-event public.contact)$(kinds "Any file" public.item public.data public.content)</array>"

# What Xcode made from project.yml's `Vulti` target, with the experiment's names.
cat > "$c/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleExecutable</key><string>$bin</string>
    $iconkey
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleLocalizations</key>
    <array><string>en</string><string>de</string><string>es</string><string>fr</string><string>it</string><string>ja</string><string>ko</string><string>nl</string><string>pl</string><string>pt-BR</string><string>zh-Hans</string></array>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    $links
    $types
    $activity
    <key>CFBundleVersion</key><string>$build</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSBonjourServices</key><array><string>$("$here/own-name.sh" SERVICE)</string>$(vb_release || echo "<string>_vbuitest._tcp</string>")<string>_vulti-check._tcp</string></array>
    <key>NSCameraUsageDescription</key><string>Scan a pairing code or take a photo to add to Files.</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSLocalNetworkUsageDescription</key><string>$(vb_release && echo "$name" || echo "Vulti Blood") talks to your phones on this network.</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>VultiCapture</key><string>$capture</string>
$(if [ -n "$profile" ] || vb_release; then     # a release build is finished here and gets its profile with its signature: Info.plist is not touched again
    echo "    <key>VultiAppGroup</key><string>$group</string>"
    echo "    <key>VultiSharedKeychainGroup</key><string>$group</string>"
fi)
</dict>
</plist>
P
printf 'APPL????' > "$c/PkgInfo"

# The entitlements. Without a profile macOS kills a program at its start for claiming the restricted ones (the keychain
# group, AutoFill), so they are left out, and keys go to the login keychain, as in first-build-signed.md.
ent="$out/$name.entitlements"
entitlements() { # PROFILE, or nothing
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0"><dict>'
    echo '    <key>com.apple.security.device.camera</key><true/>'
    if [ -n "$1" ]; then
        echo "    <key>com.apple.security.application-groups</key><array><string>$group</string></array>"
        echo "    <key>com.apple.application-identifier</key><string>$team.$id</string>"
        echo "    <key>com.apple.developer.team-identifier</key><string>$team</string>"
        echo "    <key>keychain-access-groups</key><array>$kgroups</array>"
        echo '    <key>com.apple.developer.authentication-services.autofill-credential-provider</key><true/>'
    fi
    echo '</dict></plist>'
}
entitlements "$profile" > "$ent"
[ -z "$entfile" ] || { entitlements whole > "$entfile"; [ "$(uname -s)" != Darwin ] || plutil -lint -s "$entfile"; }
[ -z "$profile" ] || cp "$profile" "$c/embedded.provisionprofile"

# Before anything is signed, and on any machine: a bundle that has the real app's host or extension in it does not stay.
python3 "$here/extension/own.py" check "$app" || { rm -rf "$app"; die "taken away again"; }

if [ $dosign = 0 ]; then echo "made, not signed: $app"; exit 0; fi

plutil -lint -s "$c/Info.plist" "$ent"
if [ -n "$profile" ]; then
    # The profile must be for this app and this team, or the app would only die at its start.
    security cms -D -i "$profile" > "$lists/profile.plist"
    has=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.application-identifier' "$lists/profile.plist")
    case "$has" in "$team.$id"|"$team.*") ;; *) die "the profile is for $has" ;; esac
fi
# Without the symbols of functions, which only a debugger reads: a trap still says where it was. The programs given stay as they are.
for f in "$c/MacOS"/* "$c/Frameworks"/*; do [ ! -f "$f" ] || strip -x "$f"; done
# From the inside out: the libraries first. macOS loads one only into a program of the same team, so with "-" for a certificate the app with one does not start.
# Its identifier is said: signed with "-", a name without a dot gets a number of codesign's own behind it.
while read -r l; do
    f=$(basename "$l" .dylib); codesign --force --options runtime "$timestamp" --sign "$sign" --identifier "$id.$(echo "${f#lib}" | tr _ -)" "$c/Frameworks/$(basename "$l")"
done < "$lists/libraries"
# The helpers' identifiers are what the app's socket check asks for; the extensions keep theirs.
while read -r h; do
    f=$(basename "$h"); codesign --force --options runtime "$timestamp" --sign "$sign" --identifier "org.vulti.blood.${f#vulti-}" "$c/MacOS/$f"
done < "$lists/helpers"
while read -r p; do codesign --verify --strict "$c/PlugIns/$(basename "$p")" || die "$(basename "$p") is not signed"; done < "$lists/plugins"
codesign --force --options runtime "$timestamp" --sign "$sign" --entitlements "$ent" "$app"

yes() { if eval "$2" >/dev/null 2>&1; then echo "$1: yes"; else echo "$1: NO"; bad=1; fi; }
bad=0
yes "the signature is whole" 'codesign --verify --deep --strict "$app"'
yes "the identifier is $id" 'codesign -dv "$app" 2>&1 | grep -qx "Identifier=$id"'
yes "hardened runtime" 'codesign -dv "$app" 2>&1 | grep -q "flags=.*runtime"'
[ "$sign" = - ] || yes "the team is $team" 'codesign -dv "$app" 2>&1 | grep -qx "TeamIdentifier=$team"'
vb_replaces && vb_release || yes "no name of the real app" '! grep -raqE "org\.vulti\.(app|mac|shared)|5BP27CHH4Y|com\.vulti\.host" "$app"'
echo "app: $app"
exit $bad
