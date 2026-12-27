#!/bin/bash
# crt.sh      builds this folder's start-up code as the libraries lld asks for: $WIN/crt
set -eu; cd "$(dirname "$0")"; W=${WIN:-/opt/win} M=$W/mingw/bin O=$W/crt; mkdir -p "$O" "$W/lib/x64"
for f in "$W"/sdk/c/um/x64/*.[lL]ib "$W"/sdk/c/ucrt/x64/*.lib; do n=${f##*/}; ln -sfn "$f" "$W/lib/x64/${n,,}"; done
I=$W/sdk/c/Include/10.0.26100.0; python3 overlay.py "$I/ucrt" "$I/um" "$I/shared" "$I/winrt" > "$W/overlay.yaml"
X="./cc.sh --target=x86_64-pc-windows-msvc -fno-builtin -O2 -ffunction-sections"; $X -c start.c -o "$O/start.o";
for f in vfprintf vsnprintf vsprintf printf fprintf snprintf sprintf sscanf; do $X -DF_$f -c stdio.c -o "$O/stdio-$f.o"; done
printf '' > "$O/none.c"; $X -c "$O/none.c" -o "$O/none.o"
for d in private string bcryptprimitives; do "$M/llvm-dlltool" -m i386:x86-64 -d $d.def -l "$O/$d.lib"; done
"$M/llvm-lib" /out:"$O/msvcrt.lib" "$O/start.o"; "$M/llvm-lib" /out:"$O/legacy_stdio_definitions.lib" "$O"/stdio-*.o
"$M/llvm-lib" /out:"$O/vcruntime.lib" "$O/private.lib" "$O/string.lib"; "$M/llvm-lib" /out:"$O/oldnames.lib" "$O/none.o"
