#!/bin/sh
# sizes-broken.sh      does release/sizes.py's check see what it is for? On a copy of the table.
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
mkdir -p "$d/release" "$d/reports/production"; cp "$here/../release/sizes.py" "$d/release/"; z() { python3 "$d/release/sizes.py" "$@"; }
say() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "WRONG $1"; bad=1; fi; }
r() { z check > "$d/said" 2>&1 && echo green || echo red; }
z put 27.6 "linux-x64 .deb" package 1000000; z put 27.7 "linux-x64 .deb" package 1019000; say "1.9 % more" "$(r)" green
z put 27.7 "linux-x64 .deb" package 1021000; say "2.1 % more" "$(r)" red
z why 27.7 "linux-x64 .deb" package "two networks"; say "the same with a word why" "$(r)" green
z put 27.8 "android-arm64 .apk" package 5; say "a version in which it was not measured is no growth" "$(r)" green
z put 27.9 "linux-x64 .deb" package 1100000; say "against the last that has it, over a gap" "$(r)" red
z put 27.9 "linux-x64 .deb" package 900000; say "smaller" "$(r)" green
echo "| by hand |" >> "$d/reports/production/sizes.md"; say "sizes.md written by hand" "$(r)" red
exit $bad
