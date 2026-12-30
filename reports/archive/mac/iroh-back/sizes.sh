#!/bin/zsh
# sizes.sh APP WORK: the bundle's file sizes as built and with strip -x on every executable, in a copy
a=$1; w=$2; rm -rf $w; mkdir -p $w; cp -R "$a" $w/raw.app; cp -R "$a" $w/x.app
for k in raw x; do find $w/$k.app -type f -perm +111 | while read f; do file -b "$f" | grep -q Mach-O || continue; [ $k = x ] && strip -x "$f" 2>/dev/null; echo "$k ${f#$w/$k.app/Contents/} $(stat -f %z "$f")"; done
echo "$k APP $(find $w/$k.app -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}') du $(du -sk $w/$k.app | cut -f1)"; done
