#!/bin/zsh
# iroh-test.sh: the app's own IrohTest (VultiHarness --iroh), once: iroh through its public relays, tailcat through the relay on this Mac
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/iroh; export VULTI_BENCH_MAP=$(cat $RELAY/blood.url) VULTI_BENCH_LIMIT=150
echo "irohtest $1 load $(sysctl -n vm.loadavg)" >> $S/dials.txt
exec $S/bench/$1/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $S/isolate-public.sb $S/bench/$1/bin/harness-pub --iroh
