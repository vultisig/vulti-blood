#!/bin/sh
# ON A MAC: the run-time check of the watch's cut word lists, with the app's own lookup code.
#
#   WATCH_OUT=<scratch folder> watch/words-same-local.sh <checkout> <VultiWatch.app | folder with words/ and core.json>
#
# Compiles <checkout>/apple/Shared/Core/Words.swift with watch/WordsSame-local.swift for this Mac, runs it on <checkout>/i18n
# (the whole lists) and on the app's lists, for every key of the manifest words-watch-local.py writes from the Swift as
# it is now, in English and the ten languages. Exit 0 only if the two outputs are the same, line for line.
# A missing key has no error in the app: tr gives the English text. That is what this would show.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd); shipped=$(cd "$2" && pwd)
out=${WATCH_OUT:?a scratch folder}; mkdir -p "$out"
python3 "$here/words-watch-local.py" "$app" -o "$out/needed" > /dev/null
cp "$here/WordsSame-local.swift" "$out/main.swift"      # code at the top of a file: Swift wants that file named main.swift
nice -n 15 xcrun swiftc -O -swift-version 5 -module-name WordsSame -o "$out/words-same" "$app/apple/Shared/Core/Words.swift" "$out/main.swift"
"$out/words-same" "$app/i18n" "$out/needed/words-watch.json" > "$out/same-whole.txt"
"$out/words-same" "$shipped" "$out/needed/words-watch.json" > "$out/same-shipped.txt"
if cmp -s "$out/same-whole.txt" "$out/same-shipped.txt"; then
    echo "words-same: the same, $(wc -l < "$out/same-whole.txt" | tr -d ' ') lines (whole lists against $shipped)"
else
    n=$(diff "$out/same-whole.txt" "$out/same-shipped.txt" | grep -c '^>' || true)
    echo "words-same: DIFFERENT in $n lines; the first, as shipped:" >&2
    diff "$out/same-whole.txt" "$out/same-shipped.txt" | grep '^>' | head -5 | cut -c1-240 >&2
    exit 1
fi
