#!/bin/sh
# On a Mac, after mac.sh SCRATCH: Apple's judge (blood/net/libtailcat/apple/ChainJudge.swift) and the roots Blood reads, on the
# same relay and on chains that are bad.  judge-mac.sh FOLDER_OF_TAILCAT_H SCRATCH       Never run where it was written.
# Wants: roots true, a no false, Apple's true; then yes, no, no, no.
set -eu
here=$(cd "$(dirname "$0")" && pwd); h=$(cd "$1" && pwd); o=$(cd "$2" && pwd)
mkdir -p "$o/inc"; cp "$h/tailcat.h" "$o/tailcat_judge.h" "$o/inc/"
printf 'module CTailcat {\n    header "tailcat.h"\n    header "tailcat_judge.h"\n    export *\n}\n' >"$o/inc/module.modulemap"
mkdir -p "$o/sw"; cp "$here/judge-mac.swift" "$o/sw/main.swift"; cp "$here/../../../blood/net/libtailcat/apple/ChainJudge.swift" "$o/sw/"
swiftc -target arm64-apple-macos14.4 -I "$o/inc" "$o/sw/main.swift" "$o/sw/ChainJudge.swift" "$o/libtailcat.a" -framework Security -o "$o/judge-mac"
"$o/judge-mac" relay "$o/region.json"
get() { openssl s_client -showcerts -servername "$1" -connect "$1:443" </dev/null 2>/dev/null | sed -n '/BEGIN CERT/,/END CERT/p' >"$o/$2.pem"; }
r=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["Nodes"][0]["HostName"])' "$o/region.json")
get "$r" relay
"$o/judge-mac" chain "$r" "$o/relay.pem"                 # yes
"$o/judge-mac" chain other.example "$o/relay.pem"        # no: another host
# One of our own, for the relay's name: from nobody known.
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$o/k" -out "$o/own.pem" -days 30 -subj "/CN=$r" -addext "subjectAltName=DNS:$r" 2>/dev/null
"$o/judge-mac" chain "$r" "$o/own.pem"                   # no: signed by itself
printf -- '-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----\n' >>"$o/relay.pem"
"$o/judge-mac" chain "$r" "$o/relay.pem"                 # no: one of them is no certificate
rm -f "$o/k"
