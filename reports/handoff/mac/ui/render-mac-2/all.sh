#!/bin/bash
# three rounds; in each: before, after, Swift in turn
cd SCRATCH; : > state.txt; rm -f before.txt after.txt swift.txt before-spin.txt *.err
idle(){ until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 5; done; }
until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<2.5)}')" = 1 ]; do sleep 5; done
for r in 1 2 3; do
 idle; ./series.sh before.txt 100 $r ./before/ui-frames all
 ./series.sh before-spin.txt 100 $r ./before/ui-frames-spin spin
 idle; ./series.sh after.txt 100 $r ./after/ui-frames all
 idle; ./series.sh swift.txt 100 $r ./after/swift-frames all
done
echo done >> state.txt
