#!/bin/sh
# carried.sh APP ...     a built Mac or iPhone app: it and each extension, framework and watch app in it has the privacy manifest and the notices of this
#                        checkout, to the byte. (The watch app: the notices, in words/; its manifest is the released one, only asked to be there.)
# carried.sh --scripts   each script and project that makes such a bundle puts them in. By their text: that a Mac makes it so, only APP says.
# Reads only, on any computer.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); bad=0 n=0
no() { echo "carried: $*" >&2; bad=$((bad + 1)); }
same() { [ -f "$2" ] || { no "$2 is not there"; return 0; }; cmp -s "$1" "$2" || no "$2 is not this checkout's"; }
notices() { same "$root/NOTICE" "$1/NOTICE"; same "$root/THIRD-PARTY-NOTICES.md" "$1/THIRD-PARTY-NOTICES.md"; }
whole() { same "$here/PrivacyInfo.xcprivacy" "$1/PrivacyInfo.xcprivacy"; notices "$1"; }
one() { # a bundle
    n=$((n + 1)); at=$1; [ ! -d "$1/Contents" ] || at=$1/Contents/Resources
    case $1 in */Watch/*.app) [ -f "$at/PrivacyInfo.xcprivacy" ] || no "$at has no PrivacyInfo.xcprivacy"; notices "$at/words" ;; *) whole "$at" ;; esac
}
if [ "${1:-}" = --scripts ]; then
    has() { n=$((n + 1)); c=$(grep -v '^ *#' "$root/$1" | grep -cF -- "$3" || :); [ "$c" = "$2" ] || no "$1 has '$3' $c times, not $2"; }
    has mac/ui-shell/bundle.sh 1 'apple-store/put.sh" "$c/Resources"'
    has mac/ext/plugins.sh 1 'apple-store/put.sh" "$x/Contents/Resources"'
    has mac/ui-shell/extensions/build.sh 1 'apple-store/put.sh" "$x/Contents/Resources"'
    has ios/ui_shell/build.sh 1 'apple-store/put.sh" "$app"'
    has ios/ext/build.sh 1 'apple-store/put.sh" "$f"'
    has ios/ext/build.sh 1 'apple-store/put.sh" "$x"'
    for f in apple-store/PrivacyInfo.xcprivacy NOTICE THIRD-PARTY-NOTICES.md; do has ios/lab/project.yml 3 "- path: ../source/$f"; done
    has watch/drop-in.sh 1 'apple-store/put.sh" --notices "$to/bindings/blood/words"'
    has ios/lab/watch.yml 1 '- path: ../watch/bindings/blood/words'
    has web-demo/publish.sh 1 'cp "$t/THIRD-PARTY-NOTICES.md" "$t/site/"'
else
    [ $# -gt 0 ] || { echo "carried: which app?" >&2; exit 2; }
    for a in "$@"; do
        [ -d "$a" ] || { no "$a is not there"; continue; }
        one "${a%/}"
        for b in "$a"/PlugIns/*.appex "$a"/Contents/PlugIns/*.appex "$a"/Frameworks/*.framework "$a"/Watch/*.app; do [ ! -d "$b" ] || one "$b"; done
    done
fi
echo "carried: looked=$n faults=$bad"; [ "$bad" -eq 0 ]
