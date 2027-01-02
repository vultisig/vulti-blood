# mk.sh TREE NAME: the emulator's library of this tree, r27/lib-NAME.so, iroh alone by the relay on this machine. Stops at the first fault; an old library is never left.
set -e; cd /root/work; . ./r27.sh; W=/root/work/r27/mk-$2; L=/root/work/r27/lib-$2.so; rm -rf $W $L
sh $1/android/ui_shell/workspace.sh $W > log/mk-$2.log 2>&1
python3 - $W <<'P'
import re,sys
w=sys.argv[1]
p=w+'/blood/net/iroh/app/app.blood'; s=open(p).read()
s,n=re.subn(r"pub const RELAYS: \[str; 4\] = \[.*?\n\]",'pub const RELAYS: [str; 1] = ["http://127.0.0.1:4200/"]',s,flags=re.S); assert n==1; open(p,'w').write(s)
p=w+'/app/core/tests_road.blood'; s=open(p).read()
t=s.replace("o.iroh = false; o.kind","o.local = false; o.iroh = true; o.kind"); assert t!=s; open(p,'w').write(t)
P
[ -z "$FAST" ] || python3 /root/work/fastpic.py $W; cd $W; if ! taskset -c ${CPUS:-2,3} blood build app --emit cdylib --target android-x64 -o $L >> ../../log/mk-$2.log 2>&1; then tail -20 ../../log/mk-$2.log; echo "RED: $2"; exit 1; fi
test -s $L; md5sum $L; rm -rf $W
