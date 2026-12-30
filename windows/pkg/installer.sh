#!/bin/bash
# installer.sh VULTI.EXE SYMBOLS.OTF OUT.exe [VERSION]      the installer, by NSIS 3.09 on Linux. Unsigned.
# WORDS is the optional i18n/words directory. Without it the app falls
# back to its built-in English, as in a standalone development build.
# The staged font check needs fontTools, as does font generation.
set -eu; here=$(cd "$(dirname "$0")" && pwd); exe=$(realpath "$1") sym=$(realpath "$2") out=$(realpath -m "$3") v=${4:-$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$here/../ui_shell/host_win.blood")}
w=$(mktemp -d)
trap 'rm -rf -- "$w"' EXIT
cp "$exe" "$w/vulti.exe"; python3 "$here/resources.py" "$w/vulti.exe" "$here/vulti.ico" "Vulti Blood Screens" "$v"; cp "$sym" "$w/symbols.otf"; cp "$here/vulti.ico" "$w/vulti.ico"; cp "${HELPERS:?the folder of windows/ui_shell/helpers.sh}"/vulti-{native-host,mcp}.exe "$w/"; cp "${LICENSE:?the text of the licence}" "$w/LICENSE.txt"
python3 -B "$here/../../linux/ui_shell/symbols.py" "$here/../../android/ui_shell/res/drawable" "$w/symbols.otf" --check windows
grep -qx "pub const HOST: str = \"$(sed -n 's/^!define HOST "\(.*\)"$/\1/p' "$here/installer.nsi")\"" "$here/../../blood/ui_app/core/own_name.blood" || { echo "the host has another name now" >&2; exit 1; }
sh "$here/extension.sh" "${EXTENSION:?the folder extension/ of the released app}" "$w/extension"
tables=
if [ -n "${WORDS:-}" ]; then
    # The shared Blood reader checks an individual file first, then the
    # pack. Keep the English plural forms beside the pack as on macOS.
    mkdir "$w/words"
    cp "$WORDS/en.json" "$w/words/en.json"
    python3 "$here/../../blood/i18n/pack.py" "$WORDS" "$w/words.pack"
    tables=-DPACKED_WORDS
fi
notices=$here/../../THIRD-PARTY-NOTICES.md; if [ -s "$notices" ]; then cp "$notices" "$w/"; tables="$tables -DNOTICES"; else echo "no THIRD-PARTY-NOTICES.md: this installer is not for people" >&2; fi
arm=$(python3 "$here/machines.py" "$w")
makensis -V2 -NOCD $arm $tables "-DFROM=$w" "-DICON=$w/vulti.ico" "-DOUT=$out" "-DVERSION=$v" "$here/installer.nsi"; ls -l "$out"
