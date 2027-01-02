#!/bin/bash
# start.sh: the packaged app, its programs not touched: macOS does not load a library of no team into a program with the hardened runtime, so the COPY that starts is signed again
# with "-" and com.apple.security.cs.disable-library-validation. Everything else is the package's.
set -u
S=$HOME/seen; rm -rf "$S"; mkdir -p "$S" "$HOME/r"; cd "$HOME/r"; here=$OLDPWD/mine/checks/mac/start; bad=0
yes() { if eval "$2"; then echo "ok    $1"; else echo "WRONG $1"; bad=1; fi; }
tar xf "$HOME/built.tar"; N="Vulti Upgrade Test"; A="$PWD/run/$N.app"; mkdir -p run; ditto "built/$N.app" "$A"
swiftc -O "$here/ax.swift" -o ax || exit 1; ./ax trust
echo "crash text in the package: $(grep -aoE '[a-z0-9_]\.blood:[0-9]' "$A/Contents/Frameworks/libvulti_blood.dylib" "$A/Contents/MacOS/vulti-blood" | wc -l)"
before=$(otool -s __TEXT __text "$A/Contents/Frameworks/libvulti_blood.dylib" | shasum -a 256)
cat > ent.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>com.apple.security.device.camera</key><true/><key>com.apple.security.cs.disable-library-validation</key><true/></dict></plist>
P
"$A/Contents/MacOS/vulti-blood" > "$S/as-it-lies.txt" 2>&1; echo "as it lies, signed by nobody: exit $?, $(head -c 300 "$S/as-it-lies.txt" | head -2)"
codesign --force --options runtime --sign - --entitlements ent.plist "$A" && codesign --verify --deep --strict "$A"
yes "the library's code is the package's" '[ "$before" = "$(otool -s __TEXT __text "$A/Contents/Frameworks/libvulti_blood.dylib" | shasum -a 256)" ]'
pic() { screencapture -x "$S/$1.png" 2> /dev/null; echo "picture $1: $(stat -f %z "$S/$1.png" 2> /dev/null || echo none)"; }
up() { open -n "$A"; for i in $(seq 100); do pid=$(pgrep -f "$A/Contents/MacOS/vulti-blood" | head -1); [ -z "$pid" ] || break; sleep 0.1; done; echo "pid ${pid:-none}"; }
up; yes "it starts" '[ -n "$pid" ]'
sleep 8; ./ax windows "$pid"; ./ax tree "$pid" | tee "$S/first.txt" | head -60; pic first
sleep 20; yes "it is there after half a minute" 'kill -0 "$pid"'; ./ax tree "$pid" > "$S/later.txt"; cmp "$S/first.txt" "$S/later.txt" || head -60 "$S/later.txt"; pic later
ps -o rss,time,state -p "$pid"
log show --last 2m --style compact --predicate 'process == "vulti-blood" OR (eventMessage CONTAINS "vulti" AND process IN {"kernel","amfid","tccd","syspolicyd"})' 2> /dev/null | tail -60 | cut -c1-260 > "$S/log.txt"; tail -25 "$S/log.txt"
ls "$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports 2> /dev/null; cp "$HOME"/Library/Logs/DiagnosticReports/vulti* "$S/" 2> /dev/null
yes "no crash report" '! ls "$HOME"/Library/Logs/DiagnosticReports/vulti* > /dev/null 2>&1'
kill "$pid"; exit $bad
