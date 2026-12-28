# the hardened copy: a walk by its arguments, and arguments it cannot hand over
. SCRATCH/mac3/e107/env.sh; cd $E/cwd; B="$E/fw/Frame Probe 107.app/Contents/MacOS/vulti-blood"; D="$E/dk/Frame Probe 107.app/Contents/MacOS/vulti-blood"; T=$(printf '\t')
OWN="$HOME/Library/Application Support/Frame Probe 107"; sum(){ [ -e "$OWN" ] && (cd "$OWN" && find . -exec stat -f '%m %z %N' {} + | sort | md5) || echo none; }
printf 'wait\tlocked\t8\npress\tUnlock\ndrop\tpicture.png\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\nrows\nstate\nend\n' > $E/mk/check.txt
for n in 1 2 3 4 5; do
 V=$E/r-W$n; rm -rf $V; cp -R $E/v-ref $V; o=$(sum); r=$($E/sb deny-keys "$B" walk $V $E/mk/check.txt 2>&1); rc=$?; echo "walk $n: rc $rc, ok $(echo "$r" | grep -c '^ok'), FAIL $(echo "$r" | grep -c '^FAIL'), $(echo "$r" | grep 'ok   rows'), own folder same: $([ "$o" = "$(sum)" ] && echo yes || echo NO)"; done
bad(){ w=$1; shift; for n in 1 2 3 4 5; do o=$(sum); s=$(date +%s%N); r=$($E/sb deny-keys "$@" 2>&1); rc=$?; e=$(date +%s%N); echo "$w $n: rc $rc, says \"$r\", $(( (e-s)/1000000 )) ms, own folder same: $([ "$o" = "$(sum)" ] && echo yes || echo NO), left running: $(pgrep -f "$E/(dk|fw)/.*vulti-blood" | wc -l | tr -d ' ')"; done; }
V=$E/r-X; rm -rf $V; cp -R $E/v-ref $V
bad "an empty argument" "$B" window ""
bad "a tab in the folder" "$B" window "$V${T}x"
bad "empty first" "$B" "" window $V
bad "setenv fails" /usr/bin/env DYLD_INSERT_LIBRARIES=$E/opens.dylib FAILSET=1 "$D" window $V
bad "one word" "$B" window
