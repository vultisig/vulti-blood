#!/bin/bash
# one queue in the order of what decides; every item waits for load under 4 and two minutes without keyboard or mouse
O=SCRATCH/mac3/e50; cd $O; . ./gate.sh
D(){ grep -qxF "$1" done.txt 2>/dev/null; }
# item <name> <command...>: once; again (at most 3 times) if somebody touched the Mac meanwhile
item(){ local n=$1; shift; D "$n" && return; local k=0
 while :; do idle; local a=$(date +%s); echo "$(date +%T) begin $n $(uptime | sed 's/.*averages/load/') idle=$(hid)s" >> q-state.txt; "$@"; local e=$(($(date +%s)-a)) h=$(hid)
  echo "$(date +%T) end $n after ${e}s idle=${h}s" >> q-state.txt; k=$((k+1)); [ $h -ge $e ] && break; echo "   touched during $n, try $k" >> q-state.txt; [ $k -ge 3 ] && break; done; echo "$n" >> done.txt; }
gs(){ rm -rf g/$1-$2; mkdir -p g/$1-$2; ./shots ./$1/glyphs.n g/$1-$2 > g/$1-$2.txt; }
gf(){ rm -rf g/film-$1-$2; ./film2 g/film-$1-$2 40 700 ./$1/glyphs.n > g/film-$1-$2.txt; }
ss(){ rm -rf st/c-$1; mkdir -p st/c-$1; ./shots ./$1/still st/c-$1 > st/c-$1.txt; }
sp(){ ./sys/sysprobe check > sysl/check-$1.txt 2> sysl/check-$1.err; echo "exit $?" >> sysl/check-$1.txt; }
inv(){ ./inv.sh $1 >> inv.txt 2>&1; }
ls1(){ rm -rf g/$2-$1; EVERY=12 ./film2 g/$2-$1 20 720 /bin/bash -c "(sleep 1.5; echo '1 scrolling') & exec ./$1/ui-frames --seconds 8 $2" > g/$2-$1.txt; }
arc(){ ./arc2 ./$1/$2 > $3; }
dots(){ ./dotfilm ./$1/dots $2 > dots-$1-$2-$3.txt; }
mem(){ local p=./$1/ui-frames; [ $1 = swift ] && p=./new/swift-frames; $p --seconds 14 $2 > /dev/null 2>&1 & local q=$!; sleep 10; { echo "== $1 $2 round $3, 10 s in"; vmmap -summary $q 2>/dev/null | grep -E '^Physical footprint|^IOSurface|^IOAccelerator|^owned unmapped .graphics'; } > mem-$1-$2-$3.txt; wait $q; }
rest(){ BLOOD_UI_FRAMES=$O/rest-$1-$3-$4.csv ./$1/$2 $3 > /dev/null 2>&1 & local q=$!; [ $3 = hold ] && sleep 26 || sleep 14; { echo "== $1 $2 $3 round $4"; vmmap -summary $q 2>/dev/null | grep -E '^Physical footprint|^IOSurface|^IOAccelerator|^owned unmapped .graphics'; } > rest-$1-$3-$4.txt; kill $q; wait $q 2>/dev/null; }
ser(){ local o=$1; shift; "$@" > $o 2> $o.err; }
c(){ local n=$1 sc=$2 r=$3 p=./$1/ui-frames; [ $n = swift ] && p=./new/swift-frames; { $p --seconds 18 $sc > /dev/null 2>&1 & q=$!; sleep 5; ws=$(pgrep -x WindowServer)
 echo "== $n $sc $(date +%T) $(uptime | sed 's/.*averages/load/')"; top -l 6 -s 2 -pid $q -pid $ws -stats pid,command,cpu,idlew,power | awk -v q=$q '$1==q || /WindowServer/' | tail -n +3; wait $q; } > cpu-$n-$sc-$r.txt; }
rec(){ local s t w tag=$1 lim=$2; shift 2; rm -rf t.trace
  xcrun xctrace record --template 'Animation Hitches' --time-limit ${lim}s --output t.trace --launch -- "$@" > ix/$tag.log 2>&1 & w=$!
  t=0; while kill -0 $w 2>/dev/null; do sleep 1; t=$((t+1)); [ $t -gt 100 ] && { echo OVERRUN $tag >> q-state.txt; kill $w; }; done
  xcrun xctrace export --input t.trace --toc 2>/dev/null | grep -oE '<duration>[^<]*|return-exit-status="[^"]*"' > ix/$tag.info
  for s in hitches hitches-updates display-surface-swap displayed-surfaces-interval; do xcrun xctrace export --input t.trace --xpath "/trace-toc/run[@number=\"1\"]/data/table[@schema=\"$s\"]" --output ix/$tag-$s.xml >/dev/null 2>&1; done; rm -rf t.trace; }
item glyphs-new-1 gs new 1; item glyphs-bef-1 gs bef 1
item sysprobe-1 sp 1; item sysprobe-2 sp 2
item glyphfilm-new-1 gf new 1; item glyphfilm-bef-1 gf bef 1
item stills-new ss new; item stills-before ss before
gf3(){ rm -rf g/film3-$1-$2; ./film3 g/film3-$1-$2 40 700 ./$1/glyphs.n > g/film3-$1-$2.txt; }
u2(){ rm -rf sf/u2-$1-$2-$3; ./unc2 sf/u2-$1-$2-$3 $2 ./$1/sec slow > unc2-$1-$2-$3.txt; }
al(){ ./filmalign2 sf/$1-al-$2 44 246 ./$1/sec steps > al-$1-$2.txt; }

for k in line curve arc; do for i in 1 2 3; do item dots-new-$k-$i dots new $k $i; done; item dots-bef-$k dots bef $k 1; done
for b in new before; do item flip-$b arc $b flip film-flip-$b.txt; done
for b in new bef old; do item tick-$b rest $b sec.n tick 1; item still-$b rest $b sec.n still 1; item hold-$b rest $b glyphs.n hold 1; done
for s in ring spin type list1000; do for b in new before swift; do item mem-$b-$s-1 mem $b $s 1; done; done
for i in 1 2 3; do item pause-blood-$i ser pause-blood-$i.txt ./new/ui-frames-pause pause; done
pcsv(){ rm -f pause-$1.csv; BLOOD_UI_FRAMES=$O/pause-$1.csv ./new/ui-frames-pause pause > pause-csv-$1.txt 2>&1; }
for i in 1; do item pausecsv-$i pcsv $i; done
for r in 1 2 3; do item ix-new-pause-$r rec new-pause-$r 40 $O/new/ui-frames-pause pause; item ix-swift-pause-$r rec swift-pause-$r 40 $O/new/swift-frames pause; done
for r in 1 2; do for b in new before swift; do p=./$b/ui-frames; [ $b = swift ] && p=./new/swift-frames; item all-$b-$r ser all-$b-$r.txt $p all; done; done
for r in 1 2 3; do for s in ring spin; do item ix-new-$s-$r rec new-$s-$r 20 $O/new/ui-frames $s; done; item ix-swift-spin-$r rec swift-spin-$r 20 $O/new/swift-frames spin; done
for r in 1 2 3; do for s in spin ring; do for b in new before swift; do item cpu-$b-$s-$r c $b $s $r; done; done; done
for i in $(seq 20); do item first-$i arc new first film-first-new-$i.txt; done
for i in $(seq 10); do item ringf-$i arc new ringf film-ringf-new-$i.txt; done
for p in endp ringp; do item $p arc new $p film-$p-new.txt; done
for r in 2 3; do for s in ring spin; do for b in new before swift; do item mem-$b-$s-$r mem $b $s $r; done; done; done
for r in 1 2; do for s in type push; do for b in new swift; do item cpu-$b-$s-$r c $b $s $r; done; done; for b in new swift; do p=./new/ui-frames; [ $b = swift ] && p=./new/swift-frames; item push-$b-$r ser push-$b-$r.txt $p push; done; done
echo ALLDONE >> q-state.txt