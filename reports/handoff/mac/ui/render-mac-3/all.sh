#!/bin/bash
touch SCRATCH/waiting; until [ -e SCRATCH/invdone ]; do sleep 2; done
# three rounds; in each: before (5f311d57 mended), new (0c65b09f), Swift in turn; then push alone, the same way
cd SCRATCH; : > state.txt; rm -f before.txt new.txt swift.txt push-*.txt *.err
idle(){ until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 5; done; }
for r in 1 2 3; do
 idle; ./series.sh before.txt 100 $r ./before/ui-frames all
 idle; ./series.sh new.txt 100 $r ./new/ui-frames all
 idle; ./series.sh swift.txt 100 $r ./new/swift-frames all
done
for r in 1 2 3; do
 idle; ./series.sh push-before.txt 30 $r ./before/ui-frames push
 idle; ./series.sh push-new.txt 30 $r env BLOOD_UI_FRAMES=SCRATCH/push-new-$r.csv ./new/ui-frames push
 idle; ./series.sh push-swift.txt 30 $r ./new/swift-frames push
done
echo done >> state.txt
