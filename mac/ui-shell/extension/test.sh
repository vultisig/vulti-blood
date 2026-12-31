#!/bin/sh
# A bundle with the extension, made by bundle.sh, and copies of it with one thing wrong: the check must let the first through alone.
#   mac/ui-shell/extension/test.sh       any machine; it signs nothing
set -eu
here=$(cd "$(dirname "$0")" && pwd); src=$here/../../../blood/ext/browser
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
printf 'program' > "$w/exe"
bundle() { "$here/../bundle.sh" --exe "$w/exe" --out "$w/$1" --extension "$2" --no-sign ${3:+--helper "$3"}; }
bundle good "$src" > "$w/said" || { cat "$w/said"; exit 1; }
app="$w/good/Vulti Blood.app"; e=Contents/Resources/BrowserExtension
bad=0
colours() { # the vaults' accents, light and dark: the app's own, in the popup, on the badge and in AutoFill's panel
    python3 -B - "$here/../../.." <<'P'
import re, sys
from pathlib import Path
r = Path(sys.argv[1]); app = (r / "blood/ui_app/screens/orbit_art.blood").read_text()
names = [n.lower() for n in re.findall(r'"(\w+)"', app[app.index("fn vault_name"):app.index("fn vault_colour")])]
want = {n: (a.lower(), b.lower()) for n, (a, b) in zip(names, re.findall(r"\(0x(\w{6})u32, 0x(\w{6})u32\)", app))}
html = (r / "blood/ext/browser/popup.html").read_text(); light, dark = (dict([("red", re.search(r'\[data-vault\] \{ --vault: #(\w{6})', h).group(1))] + re.findall(r'\n *\[data-vault="(\w+)"\] \{ --vault: #(\w{6})', h)) for h in html.split("/* The vault colours")[1].split("@media (prefers-color-scheme: dark)")[:2])
badge = dict(re.findall(r'(\w+): "#(\w{6})"', re.search(r"const BADGE = .*", (r / "blood/ext/browser/background.js").read_text()).group()))
fill = {n: (a.lower(), b.lower()) for n, a, b in re.findall(r'\("(\w+)", 0x(\w{6}), 0x(\w{6})\)', (r / "mac/ui-shell/extensions/fill/fill_ext.blood").read_text())}
ink = re.findall(r"(?<!_)primary: rgb\(0x(\w{6})\)", (r / "blood/ui_app/screens/look.blood").read_text()); main = re.findall(r"--accent: #(\w{6})", html)
bad = [x for x, y in (("the popup, light", light == {n: v[0] for n, v in want.items()}), ("the popup, dark", dark == {n: v[1] for n, v in want.items()}), ("the badge", badge == {n: v[0] for n, v in want.items()}), ("AutoFill", fill == want), ("the popup's own accent", main == [i.lower() for i in ink[::-1]])) if not y]
if len(want) != 8 or bad: sys.exit("not the app's colours: " + ", ".join(bad))
P
}
ok() { if eval "$2" > /dev/null 2>&1; then echo "$1: yes"; else echo "$1: NO"; bad=1; fi; }
ok "the copy is the experiment's" 'python3 "$here/own.py" check "$app"'
ok "only the manifest and one line differ from blood/ext/browser" '[ "$(diff -rq "$src" "$app/$e" | wc -l)" -eq 2 ] && [ "$(diff "$src/background.js" "$app/$e/background.js" | grep -c "^>")" -eq 1 ]'
ok "its icons are the red shield of the Mac's icon" 'python3 -B "$here/icons.py" same && python3 -B "$here/icons.py" check "$app/$e"'
ok "its colours are the app's" colours
host=$("$here/../own-name.sh" HOST)
ok "it asks for the host that the app installs" 'grep -qx "const NATIVE_HOST = \"$host\";" "$app/$e/background.js"'
broken() {
    cp -R "$app" "$w/b.app"; (cd "$w/b.app/$e" && eval "$2")
    if diff -r "$app" "$w/b.app" > /dev/null; then echo "$1: nothing was changed"; bad=1
    elif python3 "$here/own.py" check "$w/b.app" > /dev/null 2>&1; then echo "$1: NOT CAUGHT"; bad=1
    else echo "$1: caught"; fi
    rm -rf "$w/b.app"
}
broken "the real host" 'cp "$src/background.js" .'
broken "no host" 'grep -v "^const NATIVE_HOST" background.js > x; mv x background.js'
broken "another host" 'sed "s/$host/com.example.host/" background.js > x; mv x background.js'
broken "the real key" 'cp "$src/manifest.json" .'
broken "no key" 'grep -v "\"key\"" manifest.json > x; mv x manifest.json'
broken "the real host in another file" 'echo "com.vulti.host" >> popup.js'
broken "the real id in the program" 'printf "x\0lpoabbcehnneneflmhfkmfahdhieedgm\0" > ../../MacOS/vulti-blood'
broken "the real host between other texts of the program" 'printf "stdiocom.vulti.hostpath" > ../../MacOS/vulti-blood'
broken "the earlier id" 'echo "chrome-extension://cdjidhmjomifpbpcpkfaafcplpjeffge/" > ../hosts.json'
broken "the real add-on in Firefox" 'echo "\"vulti@vulti.app\"" > ../firefox.json'
broken "the released extension, whose version is the same" 'sed "s/^const API = .*/const API = 13;/" background.js > x; mv x background.js'
broken "a gold icon" 'python3 -c "import struct, zlib; from pathlib import Path; p = lambda n, d: struct.pack(\">I\", len(d)) + n + d + struct.pack(\">I\", zlib.crc32(n + d)); Path(\"icons/icon-32.png\").write_bytes(b\"\\x89PNG\\r\\n\\x1a\\n\" + p(b\"IHDR\", struct.pack(\">IIBBBBB\", 1, 1, 8, 6, 0, 0, 0)) + p(b\"IDAT\", zlib.compress(bytes([0, 191, 152, 95, 255]))) + p(b\"IEND\", b\"\"))"'
broken "an icon that is not there" 'rm icons/icon-48.png'
broken "the extension cut short" 'rm background.js'
# Ours has the same ending, and must pass.
cp -R "$app" "$w/b.app"; echo '"vulti-blood@vulti.app" com.vulti.blood.host '"$host"'' > "$w/b.app/$e/../ours.json"
ok "the experiment's own names pass" 'python3 "$here/own.py" check "$w/b.app"'
# The released app's folder, as scripts give it: ours is taken.
cp -R "$src" "$w/theirs"; echo "// theirs" >> "$w/theirs/background.js"
ok "another source is not taken" 'python3 "$here/own.py" make "$w/theirs" "$w/o1" && python3 "$here/own.py" make "$w/o2" && diff -r "$w/o1" "$w/o2"'
# As the Mac's build has it: in Safari's extension alone, without comments and blanks (mac/ext/plugins.sh). Ours passes; an older one is refused, and both versions are named.
if command -v node > /dev/null; then
    p=$w/VultiSafari.appex/Contents; mkdir -p "$p"; node --expose-internals "$here/../../ext/browser/slim.mjs" "$w/o2" "$p/Resources" > /dev/null
    "$here/../bundle.sh" --exe "$w/exe" --out "$w/safari" --plugin "$w/VultiSafari.appex" --no-sign > "$w/said" 2>&1 || cat "$w/said"
    ok "Safari's extension, its scripts cut short, stays in the bundle" '[ -f "$w/safari/Vulti Blood.app/Contents/PlugIns/VultiSafari.appex/Contents/Resources/background.js" ]'
    sed 's/const API=[0-9]*/const API=13/' "$p/Resources/background.js" > "$w/x"; mv "$w/x" "$p/Resources/background.js"
    if "$here/../bundle.sh" --exe "$w/exe" --out "$w/safari-old" --plugin "$w/VultiSafari.appex" --no-sign > "$w/said" 2>&1; then echo "an older one in Safari's extension: NOT CAUGHT"; bad=1
    else ok "an older one in Safari's extension: caught, and both versions named" 'grep -q "API 13) than blood/ext/browser (.*API [0-9]" "$w/said"'; fi
else echo "no node: Safari's copy is not looked at"; fi
# bundle.sh itself: a helper that knows the real host ends it, and no bundle is left.
printf 'x com.vulti.host' > "$w/vulti-native-host"
if bundle worse "$src" "$w/vulti-native-host" > "$w/said" 2>&1; then echo "a helper with the real host: NOT CAUGHT"; bad=1; else ok "a helper with the real host ends it, and no bundle is left" '[ ! -e "$w/worse/Vulti Blood.app" ]'; fi
# An extension that names its host elsewhere is not copied half changed.
cp -R "$src" "$w/moved"; sed 's/const NATIVE_HOST/let NATIVE_HOST/' "$src/background.js" > "$w/moved/background.js"
bundle moved-out "$w/moved" > "$w/said" 2>&1; ok "of an extension that changed, ours is taken" 'diff -r "$app" "$w/moved-out/Vulti Blood.app"'
if python3 -B -c 'import sys; sys.path.insert(0, sys.argv[1]); import own; from pathlib import Path; own.SOURCE = Path(sys.argv[2]); own.make(sys.argv[2], sys.argv[3])' "$here" "$w/moved" "$w/o3" > "$w/said" 2>&1; then echo "ours, changed: NOT CAUGHT"; bad=1; else ok "ours, changed: caught" 'grep -q "does not name its host" "$w/said"'; fi
# The released app's older folder, which scripts were given before: what comes out is ours all the same.
cp -R "$src" "$w/old"; sed 's/"version": "[^"]*"/"version": "26.6"/' "$src/manifest.json" > "$w/old/manifest.json"; echo "// older" >> "$w/old/popup.js"
bundle older "$w/old" > "$w/said" 2>&1; ok "another version is not taken" 'diff -r "$app" "$w/older/Vulti Blood.app"'
exit $bad
