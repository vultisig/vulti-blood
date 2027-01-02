#!/bin/sh
# check-core.sh <a crashing Blood program> <work dir>: does its crash leave a core file, as built and with
# PR_SET_DUMPABLE 0 set before main (here by a preloaded constructor; the app would call prctl itself).
# Needs a core_pattern that is a plain file name.
set -eu; P=$(readlink -f "$1"); mkdir -p "$2"; cd "$2"
case "$(cat /proc/sys/kernel/core_pattern)" in \|*|/*) echo "core_pattern is not a plain name" >&2; exit 2 ;; esac
printf '#include <sys/prctl.h>\n__attribute__((constructor)) static void f(void) { prctl(PR_SET_DUMPABLE, 0); }\n' > nodump.c
clang -shared -fPIC nodump.c -o nodump.so
ulimit -c unlimited
for how in as-built dumpable-0; do
  rm -f core*; pre=; [ $how = dumpable-0 ] && pre=$PWD/nodump.so
  got=0; LD_PRELOAD=$pre "$P" 2>/dev/null || got=$?
  n=$(ls core* 2>/dev/null | wc -l); echo "$how: exit $got, core files $n${n:+, bytes $(cat core* 2>/dev/null | wc -c)}"
done
