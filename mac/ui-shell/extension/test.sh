#!/bin/sh
# A bundle with the extension, made by bundle.sh, and copies of it with one thing wrong: the check must let the first through alone.
#   mac/ui-shell/extension/test.sh <the folder extension/ of vultisig/vulti>       any machine; it signs nothing
set -eu
here=$(cd "$(dirname "$0")" && pwd); src=${1:?the extension}
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
printf 'program' > "$w/exe"
bundle() { "$here/../bundle.sh" --exe "$w/exe" --out "$w/$1" --extension "$2" --no-sign ${3:+--helper "$3"}; }
bundle good "$src" > "$w/said" || { cat "$w/said"; exit 1; }
app="$w/good/Vulti Blood.app"; e=Contents/Resources/BrowserExtension
bad=0
ok() { if eval "$2" > /dev/null 2>&1; then echo "$1: yes"; else echo "$1: NO"; bad=1; fi; }
ok "the copy is the experiment's" 'python3 "$here/own.py" check "$app"'
cp -R "$src" "$w/theirs"; (cd "$w/theirs" && GIT_DIR="$w/none" GIT_CEILING_DIRECTORIES="$w" git apply -p1 "$here/26.9.patch")
ok "the released changes of 26.7 to 26.9 are in it" 'grep -q "\"version\": \"26.9\"" "$app/$e/manifest.json" && ! diff -q "$src/popup.js" "$app/$e/popup.js"'
ok "beside them only the manifest and one line differ" '[ "$(diff -rq "$w/theirs" "$app/$e" | wc -l)" -eq 2 ] && [ "$(diff "$w/theirs/background.js" "$app/$e/background.js" | grep -c "^>")" -eq 1 ]'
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
broken "the extension cut short" 'rm background.js'
# Ours has the same ending, and must pass.
cp -R "$app" "$w/b.app"; echo '"vulti-blood@vulti.app" com.vulti.blood.host '"$host"'' > "$w/b.app/$e/../ours.json"
ok "the experiment's own names pass" 'python3 "$here/own.py" check "$w/b.app"'
# bundle.sh itself: a helper that knows the real host ends it, and no bundle is left.
printf 'x com.vulti.host' > "$w/vulti-native-host"
if bundle worse "$src" "$w/vulti-native-host" > "$w/said" 2>&1; then echo "a helper with the real host: NOT CAUGHT"; bad=1; else ok "a helper with the real host ends it, and no bundle is left" '[ ! -e "$w/worse/Vulti Blood.app" ]'; fi
# An extension that names its host elsewhere is not copied half changed.
cp -R "$src" "$w/moved"; sed 's/const NATIVE_HOST/let NATIVE_HOST/' "$src/background.js" > "$w/moved/background.js"
if bundle moved-out "$w/moved" > "$w/said" 2>&1; then echo "an extension that changed: NOT CAUGHT"; bad=1; else echo "an extension that changed: caught"; fi
if bundle twice "$w/theirs" > "$w/said" 2>&1; then echo "an extension of another version: NOT CAUGHT"; bad=1; else echo "an extension of another version: caught"; fi
exit $bad
