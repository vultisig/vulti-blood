#!/bin/bash
O=SCRATCH; cd $O; mkdir -p ix
rec(){ # tag, cmd...
  local s tag=$1; shift; rm -rf t.trace
  echo "$(date +%T) $tag $(uptime | sed 's/.*averages/load/') locked=$(ioreg -n Root -d1 -a | grep -c CGSSessionScreenIsLocked)" >> ix/state.txt
  xcrun xctrace record --template 'Animation Hitches' --time-limit 20s --output t.trace --launch -- "$@" > ix/$tag.log 2>&1 & w=$!
  t=0; while kill -0 $w 2>/dev/null; do sleep 1; t=$((t+1)); [ $t -gt 70 ] && { echo OVERRUN $tag >> ix/state.txt; kill $w; }; done
  xcrun xctrace export --input t.trace --toc 2>/dev/null | grep -oE '<duration>[^<]*|return-exit-status="[^"]*"' > ix/$tag.info
  for s in hitches hitches-updates display-surface-swap displayed-surfaces-interval; do xcrun xctrace export --input t.trace --xpath "/trace-toc/run[@number=\"1\"]/data/table[@schema=\"$s\"]" --output ix/$tag-$s.xml >/dev/null 2>&1; done
}
idle(){ until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 3; done; }
for r in 1 2 3; do
 for s in list1000 list10000 wheel1000 push ring type resize busy spin solid glass; do
  b=$O/before/ui-frames; [ $s = spin ] && b=$O/before/ui-frames-spin
  idle; rec before-$s-$r $b $s; idle; rec after-$s-$r $O/after/ui-frames $s; [ $s = wheel1000 ] || { idle; rec swift-$s-$r $O/after/swift-frames $s; }
 done
done
rm -rf t.trace; echo done >> ix/state.txt
