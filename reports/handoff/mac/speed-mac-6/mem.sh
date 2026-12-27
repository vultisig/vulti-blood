#!/bin/zsh
# memory only: not a timing, so it does not wait for the owner or the load
E=SCRATCH/mac3/e87; cd $E
N=target/release/examples/speed; O=../e81/target/release/examples/speed; V=$E/../e60/v10000.bin
run(){ local o=logs/$1.txt; shift; uptime > $o; "$@" >> $o 2>&1; }
for i in 1 2 3; do run mem-rust-$i $N memory rust $V; run mem-new-$i $N memory blood $V; run mem-old-$i $O memory blood $V; done
export ZONES=1; run zones-rust $N memory rust $V; run zones-new $N memory blood $V; run zones-old $O memory blood $V
export BLOOD_THREADS=1; run zones-new-t1 $N memory blood $V; run zones-old-t1 $O memory blood $V; unset BLOOD_THREADS
export MallocLargeCache=0; run zones-rust-nl $N memory rust $V; run zones-new-nl $N memory blood $V; run zones-old-nl $O memory blood $V
