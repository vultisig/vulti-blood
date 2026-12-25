#!/bin/bash
L=/home/user/w; d=release; [ $2 = dev ] && d=debug
export B=$(find $L/t-$1/$d -name 'stack_pairing-*' -type f -executable -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2) T=$3
cd $L/$1/crates/vulti-core
export SPOTS=$(STACK_SHOW=1 setarch -R $B --exact $3 --nocapture --test-threads 1 2>/dev/null | grep -oE 'SPOT.*' | sed -E 's/SPOT (.*[^ ]) +(0x[0-9a-f]+) deep (.*)/\1|\2|\3/')
timeout 100 gdb -q -batch -x $L/who.py 2>&1 | grep -E '^COPY|^    |rror'
