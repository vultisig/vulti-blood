#!/bin/zsh
# verify.sh APP: what the built program can reach, from the binary itself
b="$1/Contents/MacOS/Vulti Probe4"; echo "id $(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist"), group $(plutil -extract VultiAppGroup raw "$1/Contents/Info.plist" 2>&1 | tail -1 | cut -c1-60)"
for w in org.vulti.mac org.vulti.app org.vulti.shared '/Users/Shared/Vulti' _vulti._tcp _vultiblood._tcp SMAppService persistentDomain org.vulti.blood.probe 'probe: the keychain is never used' tailcat.dev NativeMessagingHosts; do printf '%s: %s\n' "$w" "$(strings -a -n 4 "$b" | grep -cF -- "$w")"; done
echo "inline org.vulti.* constants: $(python3 -c 'import sys;d=open(sys.argv[1],"rb").read();print([w for w in ("org.vulti.mac","org.vulti.app") if w[:8].encode() in d and (w[8:].encode()+b"\0") in d])' "$b")"
codesign -dv "$1" 2>&1 | grep -e Signature -e flags; otool -L "$b" | grep -i -e service -e iroh; true
