#!/bin/zsh
# the second device: attempt 3's probe build (sandboxed, software keys, own folder). partner.sh NAME SCRIPT LIMIT
P=$M/signed/partner; B=$M/a3/pr/bin
VULTI_PROBE_DIR=$P/vault VULTI_PROBE_NAME="Test Partner" VULTI_PROBE_SCRIPT=$2 VULTI_PROBE_LIMIT=$3 VULTI_PROBE_SHOTS=$P/shots VULTI_BENCH_LIMIT=$(($3+3)) \
 $B/launch /usr/bin/sandbox-exec -D HOME=$HOME -f /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb \
 "$B/B/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $P/runs/$1.log 2>&1
