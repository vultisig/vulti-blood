#!/bin/zsh
# run.sh OUT WHAT...    OUT is build.sh's. WHAT: prepare app core bonjour tailcat all
#   RUNS=5  SIZES="1000 10000"  LOADMAX=4  WAIT=1200 (seconds to wait for a quiet Mac, then it runs anyway and says so)
# Every result is a line of OUT/results.tsv: what, run, load before, size, name, ms.
# Each run is a process of its own, under isolate.sb, ended by its own pid.
set -u
O=${1:A}; shift; here=${0:A:h}; runs=${RUNS:-5}; sizes=(${=SIZES:-1000 10000}); max=${LOADMAX:-4}; wait=${WAIT:-1200}
[ "${1:-}" = all ] && set -- prepare app core bonjour tailcat
mkdir -p $O/logs $O/shots
name=$(cat $O/bin/app-name)
# Nothing of an earlier run may be alive; and nothing of this one outlives it.
if ps -Ao comm | grep -q -e "/baseline-time/.*/bin/$name.app/" -e '/baseline-time/.*/bin/bench-'; then echo "an earlier run is still alive: not starting" >&2; exit 3; fi
child=; relay=
stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; [ -n "$relay" ] && kill -TERM $relay 2>/dev/null; child=; relay=; }
trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
go(){ "$@" & child=$!; wait $child; child=; }
load(){ sysctl -n vm.loadavg | awk '{print $2}'; }
quiet(){ local s=$SECONDS; while [ $(( $(load) >= max )) = 1 ] && [ $((SECONDS - s)) -lt $wait ]; do sleep 5; done; }
app="$O/bin/$name.app/Contents/MacOS/$name"
vault(){ echo $O/baseline-time/vaults/$1; }     # the app refuses a folder without "/baseline-time/vaults/"
keep(){ awk -F'\t' -v w=$1 -v r=$2 -v l=$3 '/^RESULT/{printf "%s\t%s\t%s\t%s\t%s\t%s\n",w,r,l,$2,$3,$4}' $4 >> $O/results.tsv
  grep -q -e '^DONE' $4 || echo "NOT DONE: $1 run $2 ($4): $(grep -e FAIL -e atal $4 | head -3)"; }
start(){ VULTI_BENCH_DIR=$(vault $1) VULTI_BENCH_N=$1 VULTI_BENCH_MODE=$2 VULTI_BENCH_LIMIT=${LIMIT:-40} go $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $here/isolate.sb \
  "$app" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)'; }
for what in $@; do
  case $what in
  prepare)
    for n in $sizes; do [ ! -e $(vault $n) ] || { echo "$(vault $n) is there already"; continue; }; mkdir -p $(vault $n); start $n prepare > $O/logs/prepare-$n.log 2>&1; tail -3 $O/logs/prepare-$n.log; done ;;
  app)
    for n in $sizes; do for r in $(seq $runs); do for m in run; do   # its launch is measured too: one window a run, no more
      quiet; l=$(load); f=$O/logs/app-$m-$n-$r.log
      [ $r$m = 1run ] && export VULTI_BENCH_SHOT=$O/shots || unset VULTI_BENCH_SHOT
      start $n $m > $f 2>&1; keep app-$m $r $l $f; done; done; done ;;
  core|bonjour|tailcat)
    for n in $sizes; do for r in $(seq $runs); do
      quiet; l=$(load); f=$O/logs/$what-$n-$r.log
      if [ $what = tailcat ]; then
        rm -f $O/map-url; mkfifo $O/relay-in.$$; $O/bin/bench-relay $O/map-url < $O/relay-in.$$ & relay=$!; exec 9> $O/relay-in.$$; rm $O/relay-in.$$
        for i in $(seq 50); do [ -s $O/map-url ] && break; sleep 0.1; done
        export VULTI_BENCH_MAP=$(cat $O/map-url)
      fi
      VULTI_BENCH_N=$n VULTI_BENCH_LIMIT=${CORELIMIT:-240} go $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $here/isolate.sb \
        $O/bin/bench-harness --baseline $what $n ${=HARNESS_ARGS:-} > $f 2>&1 9>&-
      [ $what = tailcat ] && { exec 9>&-; wait $relay 2>/dev/null; relay=; }
      keep $what $r $l $f; done; done ;;
  esac
done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$O/bin/$name.app" 2>/dev/null || true
