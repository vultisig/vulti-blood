#!/bin/zsh
E=SCRATCH/mac3/e60; cd $E
B=target-main/release/examples/speed; P=target-both/release/examples/speed
shasum -a 256 $B $P lib-main/libvulti_blood.a lib-both/libvulti_blood.a > logs/hashes.txt
for n in 1000 10000; do [ -f v$n.bin ] || $B memory make v$n.bin $n; done; ls -l v*.bin >> logs/hashes.txt
for n in 1000 10000; do for i in 1 2 3; do
 $B memory rust v$n.bin > logs/mem-rust-$n-$i.txt 2>&1; $B memory blood v$n.bin > logs/mem-main-$n-$i.txt 2>&1; $P memory blood v$n.bin > logs/mem-both-$n-$i.txt 2>&1
done
TRIM=1 $B memory rust v$n.bin > logs/mem-rust-$n-trim.txt 2>&1; TRIM=1 $B memory blood v$n.bin > logs/mem-main-$n-trim.txt 2>&1; TRIM=1 $P memory blood v$n.bin > logs/mem-both-$n-trim.txt 2>&1; done
for i in 1 2 3; do for l in main both; do o=logs/speed-$l-$i.txt; ./gate.sh > $o; target-$l/release/examples/speed "10000 logins" >> $o 2>&1; echo "after: $(uptime)" >> $o; ioreg -c IOHIDSystem -d 4 | awk '/"HIDIdleTime"/{print "idle after:", $NF/1e9; exit}' >> $o; done; done
echo DONE
