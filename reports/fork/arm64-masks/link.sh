# link.sh <name>: links <name>.a (blood build masks --emit staticlib --target aarch64-linux-gnu --emit-header masks.h) for arm64 and runs it under qemu
L=/usr/aarch64-linux-gnu/lib; I=/usr/aarch64-linux-gnu/include
clang-18 --target=aarch64-linux-gnu -O1 -mno-outline-atomics -nostdinc -isystem $(clang-18 -print-resource-dir)/include -isystem $I -I. -c main.c -o main.o || exit 1
ld.lld-18 -o $1.arm $L/crt1.o $L/crti.o main.o $1.a -L$L -L/usr/aarch64-linux-gnu/lib -lm -lc $L/crtn.o -dynamic-linker /lib/ld-linux-aarch64.so.1 2>&1 | grep -E 'undefined|error' | sort -u | head -20
llvm-objdump-18 -d --no-show-raw-insn $1.a 2>/dev/null | awk '/^[0-9a-f]+ </{f=$2} /umov\t|mov\tv[0-9]+\.b\[|smov/{n++; m[f]++} END{print "lane moves in the archive: " n+0; for(x in m) if (m[x]>15) print m[x], x}' | sort -rn | head -20
qemu-aarch64 -L /usr/aarch64-linux-gnu $1.arm; echo rc=$?
