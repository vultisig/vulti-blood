#!/bin/sh
# links_test.sh      links.sh takes a program that is linked as ours are, and refuses each that is not. Needs clang and lld of cc.sh's version, or those of CC; for any machine.
set -eu
here=$(cd "$(dirname "$0")" && pwd); cc=${CC:-$(sh "$here/cc.sh" 2> /dev/null)}; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; bad=0
echo 'int main(void) { return 0; } int (*at)(void) = main; int (*const more[40])(void) = { main, main, main };' > "$t/a.c"
made() { o=$1; shift; "$cc" -fuse-ld=lld -pie -fPIE -Wl,-z,relro,-z,now -Wl,-z,pack-relative-relocs "$t/a.c" -o "$t/$o" "$@"; }
made good; made lazy -Wl,-z,lazy; made norelro -Wl,-z,norelro; made stack -Wl,-z,execstack; made unpacked -Wl,-z,nopack-relative-relocs
is() { # WHAT YES|NO ARCH NEEDS PROGRAM WORDS
    if sh "$here/links.sh" "$3" "$4" "$t/good" "$t/$5" 2> "$t/said"; then got=yes; else got=no; fi
    if [ "$got" = "$2" ] && { [ -z "$6" ] || grep -q "$6" "$t/said"; }; then echo "ok   $1"; else echo "FAIL $1: $got, $(cat "$t/said")"; bad=1; fi
}
new='libc6 (>= 2.38), libdbus-1-3 (>= 1.9.14)' old='libc6 (>= 2.34), libdbus-1-3 (>= 1.9.14)'
is "linked as ours" yes arm64 "$new" good ''; is "the same for x86-64" yes amd64 "$new" good ''; 
# The good one stands beside each below: on x86-64 with an older C library it is the packed one that is refused, so this line has the other alone.
sh "$here/links.sh" amd64 "$old" "$t/unpacked" && echo "ok   x86-64, not packed, an older C library" || { echo "FAIL x86-64, not packed"; bad=1; }
is "bound later" no arm64 "$new" lazy 'BIND_NOW'; is "no RELRO" no arm64 "$new" norelro 'no RELRO'; is "a stack that runs" no arm64 "$new" stack 'not RW'
is "arm64, not packed" no arm64 "$new" unpacked 'not packed'; is "packed for an older C library" no arm64 "$old" good 'from 2.36'; is "no C library named" no arm64 "libdbus-1-3" good 'from 2.36'
exit $bad
