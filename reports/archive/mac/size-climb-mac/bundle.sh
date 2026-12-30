# bundle.sh <tag> <exe>: helpers and the signed bundle of the clone as it stands; sizes. Never started, never registered.
. SCRATCH/e100/env.sh
[ -z "$VV" ] || V=$VV
o=$E/bun/$1; rm -rf $o; mkdir -p $o; cd $E/cwd
$V/mac/ui-shell/helpers.sh --folder "Vulti Blood Screens" $o/helpers > $o/helpers.log 2>&1; echo "helpers rc $?"
$V/mac/ui-shell/bundle.sh --screens --exe $2 --out $o --sign $SIGN --words DEV/vulti/i18n/words --helper $o/helpers/vulti-mcp --helper $o/helpers/vulti-native-host > $o/bundle.log 2>&1; echo "bundle rc $?"
a="$o/Vulti Blood Screens.app"; python3 - "$a" "$1" <<'P'
import os,sys,subprocess
a=sys.argv[1]; tot=0; rows=[]
for d,_,fs in os.walk(a):
    for f in fs:
        p=os.path.join(d,f); n=os.lstat(p).st_size; tot+=n; rows.append((n,os.path.relpath(p,a)))
z=len(subprocess.run(['ditto','-c','-k','--keepParent',a,'-'],capture_output=True).stdout)
exe=[n for n,p in rows if p.endswith('vulti-blood')][0]
print(sys.argv[2],'bundle',tot,'program',exe,'zipped',z)
for r in sorted(rows,reverse=True): print('  ',*r)
P
