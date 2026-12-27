. SCRATCH/mac3/e80/env.sh; cd $E; . ./gate.sh; O=$E/r; cd $O
again(){ local n=$1; shift; for k in 1 2 3; do gate 4 $n; "$@"; touched $n | tee /dev/stderr | grep -q TOUCHED || break; done 2>&1; }
fr(){ $1/ui-frames --seconds 6 push pages sheet rows lock > motion-$1-$2.txt 2>&1; }
for i in 1 2 3; do again motion$i fr new $i; again motion-old$i fr old $i; done
for s in sheet lock; do again csv$s sh -c "BLOOD_UI_FRAMES=$O/late-$s.csv new/ui-frames --seconds 6 $s > late-$s.txt 2>&1"; done
mode(){ case $1 in unset) unset BLOOD_UI_REST;; *) export BLOOD_UI_REST=$1;; esac; }
pau(){ mode $1; new/ui-frames pause > pause-$1-$2.txt 2>&1; mode unset; }
rec(){ local s w tag=$1 m=$2 lim=40 e; e=(); [ $m = unset ] || e=(--env BLOOD_UI_REST=$m); rm -rf t.trace
  xcrun xctrace record --template 'Animation Hitches' --time-limit ${lim}s --output t.trace "${e[@]}" --launch -- $O/new/ui-frames pause > ix/$tag.log 2>&1 & w=$!
  t=0; while kill -0 $w 2>/dev/null; do sleep 1; t=$((t+1)); [ $t -gt 100 ] && { echo OVERRUN $tag; kill $w; }; done
  for s in hitches-updates display-surface-swap displayed-surfaces-interval; do xcrun xctrace export --input t.trace --xpath "/trace-toc/run[@number=\"1\"]/data/table[@schema=\"$s\"]" --output ix/$tag-$s.xml >/dev/null 2>&1; done; rm -rf t.trace; }
for i in 1 2 3; do for m in unset tx keep; do again ix$m$i rec $m-pause-$i $m; done; done
for i in 1 2 3; do for m in unset tx keep; do again pause$m$i pau $m $i; done; done
nine(){ mode $1; new/ui-frames-nine --seconds 14 pause > /dev/null 2>&1 & local p=$!; sleep 6; vmmap -summary $p | grep '^Physical footprint: ' | sed "s/^/$1 $2 while letters come /" >> rest.txt; sleep 6.6; vmmap -summary $p | grep '^Physical footprint: ' | sed "s/^/$1 $2 5 s after the last letter /" >> rest.txt; kill $p; wait $p 2>/dev/null; mode unset; }
rm -f rest.txt; for i in 1 2 3; do for m in unset tx keep; do again nine$m$i nine $m $i; done; done
for i in 1 2 3 4 5 6 7 8; do again inv$i sh -c "sed 's/^for i in.*/for b in new old; do one \$b over $i; done/' inv.sh > inv1.sh; bash inv1.sh >> inv-$i.tmp"; done
now(){ python3 -c 'import time;print("%.4f"%time.clock_gettime(time.CLOCK_UPTIME_RAW))'; }
unc(){ ./secfilm sf/$1-unc-$2 44 246 ./$1/sec steps > sec-$1-unc-$2.txt 2>&1 & s=$!; sleep 1.5; : > sec-$1-unc-$2.cov
 while pgrep -P $s sec >/dev/null; do a=$(now); ./front 560 120 660 640 1.37; echo "$a $(now)" >> sec-$1-unc-$2.cov; sleep 0.9; done; wait $s; }
for i in 1 2; do for b in new old; do again unc$b$i unc $b $i; done; done
pg(){ rm -rf pg-$1; ./film2 pg-$1 20 640 ./$1/ui-frames --seconds 4 pages > pg-$1.txt 2>&1; }
cp $M/e50/film2 .; for b in new old; do again pg$b pg $b; done
echo ALLDONE | tee -a ../state.txt
