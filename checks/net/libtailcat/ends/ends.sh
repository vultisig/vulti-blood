#!/bin/sh
# ends.sh TAILCAT_FOLDER OUT [CASES]: ours and Go's `LocalAddresses` side by side (ends.py). TAILCAT_FOLDER as ../../tailcat has it. Linux.
set -eu
here=$(cd "$(dirname "$0")" && pwd); tc=$(cd "$1" && pwd); mkdir -p "$2"; out=$(cd "$2" && pwd)
"$here/../../tailcat/stage.sh" "$out/ws"
rm -rf "$out/ws/checks"; mkdir -p "$out/ws/checks/net/libtailcat/ends"; cp "$here"/*.blood "$out/ws/checks/net/libtailcat/ends/"
cp "$here/inside.blood" "$out/ws/blood/net/libtailcat/"; sed -i.was 's/^shareable extern service AddressesC/pub &/' "$out/ws/blood/net/libtailcat/interfaces.blood"
rm "$out/ws/checks/net/libtailcat/ends/inside.blood" "$out/ws/blood/net/libtailcat/interfaces.blood.was"
sed -i.was 's#"blood/net/\*"#"blood/net/*", "checks/net/libtailcat/ends"#' "$out/ws/workspace.blood"; rm "$out/ws/workspace.blood.was"
(cd "$out/ws" && BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/cache} blood --db "$out/db" build ends_check.main --release -o "$out/blood-ends")
rm -rf "$tc/peer/ends"; mkdir -p "$tc/peer/ends/rib"; cp "$here/main.go" "$tc/peer/ends/"; cp "$here/rib.go" "$tc/peer/ends/rib/"
# Go's own reader, with the constants of Apple's systems.
go=$(go env GOROOT)/src
for f in address interface interface_classic interface_multicast message sys sys_darwin; do
    [ -f "$go/internal/routebsd/$f.go" ] || continue
    sed -e '/^\/\/go:build/d' -e 's/^package .*/package rib/' -e 's/syscall\.\([A-Z]\)/d_\1/g' -e 's/runtime\.GOOS/"darwin"/g' -e '/^\t"runtime"$/d' -e '/^\t"syscall"$/d' -e '/^import "syscall"$/d' "$go/internal/routebsd/$f.go" >"$tc/peer/ends/rib/$(echo $f | tr -d _).go"
done
python3 - "$go/syscall" "$tc/peer/ends/rib" <<'P'
import glob, re, sys
at, to = sys.argv[1:]
known = dict(re.findall(r"^\s+(\w+)\s+= (0x[0-9a-f]+|\d+)$", open(at + "/ztypes_darwin_arm64.go").read() + open(at + "/zerrors_darwin_arm64.go").read(), re.M))
used = sorted({x for f in glob.glob(to + "/*.go") for x in re.findall(r"\bd_(\w+)", open(f).read())})
open(to + "/constants.go", "w").write("package rib\n\nconst (\n" + "".join(f"\td_{x} = {known[x]}\n" for x in used if x in known) + ")\n")
print("Go's constants not found:", [x for x in used if x not in known])
P
mod=$(sed -n 's/^module //p' "$tc/peer/go.mod"); sed -i "s#example.invalid/rib#$mod/ends/rib#" "$tc/peer/ends/main.go"
(export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH="$tc/gopath" GOCACHE="$tc/gocache"
 cd "$tc/peer" && go build -o "$out/go-ends" ./ends)
cc -shared -fPIC -Wall -Werror -o "$out/system.so" "$here/system.c"
cd "$out" && python3 "$here/ends.py" ./go-ends ./blood-ends ./system.so "${3:-2000}"
