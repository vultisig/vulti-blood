#!/bin/bash
# crt.sh      builds this folder's start-up code as the libraries lld asks for: $WIN/crt, and $WIN/crt-arm64 where the SDK's part for it is
set -eu; cd "$(dirname "$0")"; W=${WIN:-/opt/win} M=$W/mingw/bin I=$W/sdk/c/Include/10.0.26100.0; python3 overlay.py "$I/ucrt" "$I/um" "$I/shared" "$I/winrt" > "$W/overlay.yaml"
for a in x64 arm64; do
    [ -d "$W/sdk/c/um/$a" ] || continue; if [ $a = x64 ]; then O=$W/crt t=x86_64 m=i386:x86-64; else O=$W/crt-arm64 t=aarch64 m=arm64; fi; mkdir -p "$O" "$W/lib/$a"
    for f in "$W"/sdk/c/um/$a/*.[lL]ib "$W"/sdk/c/ucrt/$a/*.lib; do n=${f##*/}; ln -sfn "$f" "$W/lib/$a/${n,,}"; done
    X="./cc.sh --target=$t-pc-windows-msvc -fno-builtin -O2 -ffunction-sections"; $X -c start.c -o "$O/start.o"
    for f in vfprintf vsnprintf vsprintf printf fprintf snprintf sprintf sscanf; do $X -DF_$f -c stdio.c -o "$O/stdio-$f.o"; done
    printf '' > "$O/none.c"; $X -c "$O/none.c" -o "$O/none.o"
    for d in private string bcryptprimitives; do "$M/llvm-dlltool" -m $m -d $d.def -l "$O/$d.lib"; done
    "$M/llvm-lib" /out:"$O/msvcrt.lib" "$O/start.o"; "$M/llvm-lib" /out:"$O/legacy_stdio_definitions.lib" "$O"/stdio-*.o
    "$M/llvm-lib" /out:"$O/vcruntime.lib" "$O/private.lib" "$O/string.lib"; "$M/llvm-lib" /out:"$O/oldnames.lib" "$O/none.o"
done
