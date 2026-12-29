#!/bin/sh
# The app, its two sibling helpers and the renderer must target the
# package architecture. objdump can disassemble both 32- and 64-bit x86.
set -eu
[ "$#" -eq 5 ] || exit 2
arch=$1
shift
export LC_ALL=C

machine() {
    header=$(readelf -hW -- "$1") || return 1
    printf '%s\n' "$header" | awk '
        $1 == "Class:" { class = $2 }
        $1 == "Data:" { order = $(NF-1) }
        $1 == "Machine:" { sub(/^.*Machine: +/, ""); cpu = $0 }
        END {
            if (!class || !order || !cpu) exit 1
            print class, order, cpu
        }'
}

expected=
for file do
    actual=$(machine "$file") || { echo "Invalid ELF header: $file" >&2; exit 1; }
    if [ -z "$expected" ]; then
        case "$arch" in
            amd64) expected='ELF64 little Advanced Micro Devices X86-64' ;;
            arm64) expected='ELF64 little AArch64' ;;
            i386) expected='ELF32 little Intel 80386' ;;
            *) expected=$actual ;;
        esac
    fi
    if [ "$actual" != "$expected" ]; then
        echo "Cannot package $file for $arch: expected $expected, got $actual" >&2
        exit 1
    fi
done
