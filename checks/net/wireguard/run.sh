#!/bin/sh
# Everything against wireguard-go: run.sh SCRATCH TAILCAT [ROUNDS]. Both back ends, two seeds, then the
# search for secrets. TAILCAT holds gopath and gocache (reports/net/tailcat-wire.md). No socket is opened,
# nothing is downloaded; about 2 minutes with 40,000 rounds. `blood` (reports/fork/upstream-0.0.23/use.sh) and `go` on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd); rounds=${3:-40000}
"$here/build-go.sh" "$out" "$2"
for b in libllvm clang; do "$here/build-blood.sh" "$out" $b; done
# The program is run by its path, so nothing old can be tested; but the two must differ.
for b in libllvm clang; do objdump -d --no-show-raw-insn "$out/wgpeer-$b" | sed 1,3d | sha256sum | cut -c1-16 >"$out/$b.code"; echo "$b: machine code $(cat "$out/$b.code")"; done
cmp -s "$out/libllvm.code" "$out/clang.code" && { echo "both back ends gave the same code"; exit 1; }
r=0
for b in libllvm clang; do for s in 1 2; do
    "$out/go/vn.test" -peer "$out/wgpeer-$b" -seed $s -rounds "$rounds" >"$out/$b-$s.txt" 2>&1 || r=1
    sed "s/^/$b, seed $s: /" "$out/$b-$s.txt"
done; done
for b in libllvm clang; do "$here/ct/run.sh" "$out" $b >"$out/ct-$b.txt" 2>&1 || r=1; sed "s/^/$b: /" "$out/ct-$b.txt"; grep -q "SECRETS LEFT" "$out/ct-$b.txt" && r=1; done
exit $r
