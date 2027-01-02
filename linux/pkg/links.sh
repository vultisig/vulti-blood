#!/bin/sh
# links.sh ARCH NEEDS PROGRAM...      how the package's programs are linked; the package is not made otherwise. NEEDS: what the .deb says that it depends on.
# Each: what was set at the start can not be written afterwards (RELRO, and bound at once), and no stack is run as code. For arm64 the table of relative relocations is
# packed (arm64.sh's compiler asks for it, and so does an arm64 machine's own): the package made here and the one made there are the same file. The C library reads it from 2.36 on.
set -eu
arch=$1 needs=$2; shift 2; export LC_ALL=C
no() { echo "links: $1: $2" >&2; exit 1; }
for f do
    l=$(readelf -lW -- "$f") && d=$(readelf -dW -- "$f") || no "$f" "no program"
    printf '%s\n' "$l" | grep -q '^ *GNU_RELRO ' || no "$f" "no RELRO"
    printf '%s\n' "$d" | grep -q '(FLAGS_1).* NOW' || no "$f" "not bound at the start (BIND_NOW)"
    s=$(printf '%s\n' "$l" | awk '$1 == "GNU_STACK" { print $7 }'); [ "$s" = RW ] || no "$f" "its stack is '$s', not RW"
    if printf '%s\n' "$d" | grep -q '(RELR)'; then packed=yes; else packed=; fi
    [ "$arch" != arm64 ] || [ -n "$packed" ] || no "$f" "its relocations are not packed: the linker did not take arm64.sh's option"
    [ -z "$packed" ] || {
        readelf -VW -- "$f" | grep -q 'GLIBC_ABI_DT_RELR' || no "$f" "packed, and it does not say that the C library has to read that"
        v=$(printf '%s\n' "$needs" | sed -n 's/.*libc6 (>= 2\.\([0-9]*\)).*/\1/p'); [ "${v:-0}" -ge 36 ] || no "$f" "packed, and the package asks for no C library from 2.36 on: $needs"
    }
done
