#!/bin/sh
# Which compiler and which toolkit commit each platform is built with today, read out of the files that the builds themselves read.
# No document repeats these: BUILDING.md sends its reader here. When the pin moves, these files change and nothing else has to.
#   scripts/pins.sh            a table on stdout
#   scripts/pins.sh --check    exit 1 if a file below no longer names a commit (the table would then be silent about a platform)
set -eu
root=$(cd "$(dirname "$0")/.." && pwd); bad=0
echo "compiler (BLOOD_VERSION): $(cat "$root/BLOOD_VERSION")"
echo "  the hash in it is the Mac build's; a Linux build of the same version has another"
echo
echo "toolkit (vultisig/blood), by the script that takes it; the second column is the compiler it is for:"
while read -r platform file; do
    lines=$(grep -nE '[0-9a-f]{40}' "$root/$file" | grep -vE '^\s*[0-9]+:\s*#' || true)
    if [ -z "$lines" ]; then echo "  $platform: $file names no commit" >&2; bad=1; continue; fi
    echo "$lines" | while IFS= read -r l; do
        commit=$(echo "$l" | grep -oE '[0-9a-f]{40}' | head -1)
        case "$l" in *"0.0."[0-9]*) for=$(echo "$l" | grep -oE '0\.0\.[0-9]+' | head -1) ;; *) for=default ;; esac
        case "$l" in *web*) for="$for, web" ;; esac
        printf '  %-14s %-12s %s  (%s:%s)\n' "$platform" "$for" "$commit" "$file" "${l%%:*}"
    done
done <<X
app blood/ui_app/workspace.sh
android android/ui_shell/toolkit.sh
ios ios/ui_shell/workspace.sh
linux linux/ui_shell/workspace.sh
windows windows/ui_shell/workspace.sh
watch watch/view/workspace.sh
watch-apple watch/apple-preview/workspace.sh
X
[ "${1:-}" != --check ] || exit $bad
