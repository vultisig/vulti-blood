#!/bin/sh
# The standard menu titles as the Swift app shows them, in Vulti's languages: menuwords.sh <output folder>      on a Mac, half a minute
# Makes a bundle named Vulti with an id of its own, starts it once a language, changes no setting. Writes <output>/menu-words.tsv.
set -eu
mkdir -p "${1:?output folder}"; out=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd)
app=$out/menuwords/Vulti.app; rm -rf "$out/menuwords"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
langs="en de es fr it ja ko nl pl pt-BR zh-Hans"
xcrun swiftc -O -parse-as-library "$here/menuwords.swift" -o "$app/Contents/MacOS/menuwords"
{ echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
  echo '<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>org.vulti.blood.menuwords</string><key>CFBundleName</key><string>Vulti</string>'
  echo '<key>CFBundleExecutable</key><string>menuwords</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleDevelopmentRegion</key><string>en</string>'
  echo '<key>CFBundleLocalizations</key><array>'; for l in $langs; do echo "<string>$l</string>"; done; echo '</array></dict></plist>'; } > "$app/Contents/Info.plist"
codesign --force --sign - "$app"
: > "$out/menu-words.tsv"
for l in $langs; do "$app/Contents/MacOS/menuwords" -AppleLanguages "($l)" >> "$out/menu-words.tsv" 2>> "$out/menuwords/errors.txt" || echo "$l: ended badly"; done
cut -f1 "$out/menu-words.tsv" | sort | uniq -c; echo "written: $out/menu-words.tsv"
# Which of the system's own tables hold the German ones: only to know, nothing of ours should read them.
awk -F'\t' '$1=="de" && $3 ~ /^(undo|redo|cut|selectAll|unhideAll|arrangeInFront|performMiniaturize)/ {print $6}' "$out/menu-words.tsv" | sort -u | while read -r t; do
  for f in /System/Library/Frameworks/AppKit.framework/Resources/*.loctable /System/Library/Frameworks/SwiftUI*.framework/Resources/*.loctable; do
    [ -f "$f" ] && plutil -convert json -o - "$f" 2>/dev/null | grep -qF "\"$t\"" && echo "$t: ${f#/System/Library/Frameworks/}"; done || true; done
