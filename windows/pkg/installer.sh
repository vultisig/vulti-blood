#!/bin/bash
# installer.sh VULTI.EXE SYMBOLS.OTF OUT.exe [VERSION]      the installer, by NSIS 3.09 on Linux. Unsigned.
# WORDS is the optional i18n/words directory. Without it the app falls
# back to its built-in English, as in a standalone development build.
# The staged font check needs fontTools, as does font generation.
# VERSION: by default release/version's, the one number that people see (decision 103). The names: blood/ui_app/core/own_name.blood's; in a release build (VB_KIND=release,
# release/lib.sh) VULTI_APP_NAME, VULTI_BUNDLE_ID and VULTI_HOST_NAME, with no default; the words "an experiment" stay until the owner says VULTI_REVIEWED=yes. Every file in it has the
# commit's time, and the experiment's copy of the browser extension is left out. MSI: a path; then the same files go into an MSI there too (msi.py). STAGE: a new folder to lay the installer's files in, which then stays; without it a temporary one.
set -eu; here=$(cd "$(dirname "$0")" && pwd); exe=$(realpath "$1") sym=$(realpath "$2") out=$(realpath -m "$3")
vb_root=$(cd "$here/../.." && pwd); . "$vb_root/release/lib.sh"
v=${4:-$VB_VERSION} four=${4:-$VB_VERSION}.0.0.0; four=$(echo "$four" | cut -d. -f1-4)   # Windows' fixed number has four places: 26.64.0.0
name=$(vb_name NAME) id=$(vb_name ID) host=$(vb_name HOST)
for x in "$name" "$id" "$host"; do case $x in ''|*[\"\\\$\`]*) vb_die "'$x' cannot be a name in the installer" ;; esac; done
if vb_reviewed; then about=$name; else about="$name: an experiment, for test vaults alone"; fi
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH TZ=UTC LC_ALL=C
if [ -n "${STAGE:-}" ]; then mkdir -p "$STAGE"; [ -z "$(ls -A "$STAGE")" ] || vb_die "STAGE $STAGE is not empty"; w=$(cd "$STAGE" && pwd); else w=$(mktemp -d); trap 'rm -rf -- "$w"' EXIT; fi
ico=$(python3 "$vb_root/release/look.py" file windows/pkg/vulti.ico)
cp "$exe" "$w/vulti.exe"; python3 "$here/resources.py" "$w/vulti.exe" "$ico" "$name" "$v"; cp "$sym" "$w/symbols.otf"; cp "$ico" "$w/vulti.ico"; cp "${HELPERS:?the folder of windows/ui_shell/helpers.sh}"/vulti-{native-host,mcp}.exe "$w/"; cp "${LICENSE:?the text of the licence}" "$w/LICENSE.txt"
python3 -B "$here/../../linux/ui_shell/symbols.py" "$here/../../android/ui_shell/res/drawable" "$w/symbols.otf" --check windows
# The extension that a test build carries has the experiment's key, name and host (mac/ui-shell/extension/own.py). A release build's comes from the
# browsers' stores (release/extensions.py) and is not in the installer.
tables=; ext=
if ! vb_release; then sh "$here/extension.sh" "${EXTENSION:-$vb_root/blood/ext/browser}" "$w/extension"; ext=-DEXTENSION; fi
if [ -n "${WORDS:-}" ]; then
    # The shared Blood reader checks an individual file first, then the
    # pack. Keep the English plural forms beside the pack as on macOS.
    mkdir "$w/words"
    cp "$WORDS/en.json" "$w/words/en.json"
    python3 "$here/../../blood/i18n/pack.py" "$WORDS" "$w/words.pack"
    tables=-DPACKED_WORDS
fi
python3 "$vb_root/checks/notices/parts.py" put windows "$w/notices"; cp "$w/notices/NOTICE" "$w/notices/THIRD-PARTY-NOTICES.md" "$w/"; rm -r "$w/notices"
arm=$(python3 "$here/machines.py" "$w")
# The same commit, the same bytes: NSIS keeps each file's time, and stamps the installer and the uninstaller with SOURCE_DATE_EPOCH.
find "$w" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
makensis -V2 -NOCD $arm $tables $ext "-DNAME=$name" "-DID=$id" "-DHOST=$host" "-DABOUT=$about" "-DFROM=$w" "-DICON=$w/vulti.ico" "-DOUT=$out" "-DVERSION=$v" "-DFOUR=$four" "$here/installer.nsi"; ls -l "$out"
[ -z "${MSI:-}" ] || { HOST=$host python3 "$here/msi.py" "$w" "$MSI" "$name" "$id" "$v" "$([ -n "$arm" ] && echo arm64 || echo x64)"; ls -l "$MSI"; }
