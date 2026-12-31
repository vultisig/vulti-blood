#!/bin/bash
# THROWAWAY. ends.sh <workspace> <machine>: two tests of the link, three times alone and three times in the whole fast suite, with each one's time; and the
# threads of any test program that runs longer than LONG seconds.
ws=$1; m=$2; LONG=${LONG:-60}; export BLOOD_NO_VERDICT_CACHE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; cd "$ws" || exit 2
A="a link that ended on one side without a word"; B="a vault that is more than one package holds"
watch() { while sleep 5; do for p in $(pgrep -f cohort.bin); do t=$(ps -o etimes= -p $p 2> /dev/null | tr -d ' '); [ "${t:-0}" -ge $LONG ] || continue; [ ! -e /tmp/seen.$p.$((t / 30)) ] || continue; : > /tmp/seen.$p.$((t / 30))
    echo "THREADS $m $1 pid $p after $t s, cpu $(ps -o time= -p $p), $(tr '\0' ' ' < /proc/$p/cmdline | sed 's/.*cohort.bin/cohort.bin/'), $(ls /proc/$p/task | wc -l) threads"; sudo timeout 40 gdb -p $p -batch -ex 'thread apply all bt 24' 2> /dev/null | grep -E '^Thread|^#' | cut -c1-220 | sed "s/^/  $m $1 $p /"; done; done; }
one() { # <how> <n> <args>
    watch "$1.$2" & w=$!; rc=0; blood test app "${@:3}" --slowest 2000 --show-output < /dev/null > said 2>&1 || rc=$?; kill $w; wait $w 2> /dev/null
    for t in "$A" "$B"; do echo "TIME machine $m $1 $2: $(grep -F "$t" said | grep -oE '^ *[0-9]+ ms' | head -1 | tr -s ' ') : $t"; done
    echo "SUITE machine $m $1 $2: rc $rc $(grep '^.*listed=' said | tail -1)"; grep -E "^ *timeout cases|^ *fail cases|assert failed" said | cut -c1-300 | sed "s/^/BAD machine $m $1 $2: /"; }
echo "machine $m: $(nproc) cores, $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2)"
for i in ${ALONE:-1 2 3}; do one alone $i -k "$A" -k "$B"; done
for i in ${BESIDE:-1 2 3}; do one suite $i --skip-tag slow; done
