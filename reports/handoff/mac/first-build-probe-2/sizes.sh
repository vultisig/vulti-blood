#!/bin/sh
# sizes.sh <Products/Release> <scratch>
A="$1/Vulti Blood.app"; T=$2; rm -rf "$T"; mkdir -p "$T"; cp -R "$A" "$T/raw.d"; cp -R "$A" "$T/x.d"; cp -R "$A" "$T/s.d"
ex="Contents/MacOS/Vulti Blood|Contents/MacOS/vulti-mcp|Contents/MacOS/vulti-native-host|Contents/PlugIns/VultiMacAutoFill.appex/Contents/MacOS/VultiMacAutoFill|Contents/PlugIns/VultiSafari.appex/Contents/MacOS/VultiSafari"
IFS='|'; for e in $ex; do strip -x "$T/x.d/$e" 2>/dev/null; strip "$T/s.d/$e" 2>/dev/null; done
for d in raw.d x.d s.d; do echo "== $d sum $(find "$T/$d" -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}') du $(du -sk "$T/$d" | cut -f1)"
 for e in $ex; do echo "$(stat -f %z "$T/$d/$e") $(lipo -archs "$T/$d/$e") $e"; done
 for p in VultiMacAutoFill VultiSafari; do echo "$(find "$T/$d/Contents/PlugIns/$p.appex" -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}') $p.appex"; done; done
