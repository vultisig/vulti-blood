# os.sh <tree> <tag>: the four other systems' workspaces made on this Mac and checked for their own target
. SCRATCH/mac3/e104/env.sh; unset UI_REV
for s in linux:linux-x64 windows:windows-x64 ios:ios-arm64 android:android-arm64; do n=${s%%:*} t=${s#*:}; w=$E/os/$2-$n; rm -rf $w; mkdir -p $E/os
  if VB_FOR=$n PATH=$E/shim:$PATH nice -n 19 sh $1/$n/ui_shell/workspace.sh $w > $w.log 2>&1; then (cd $w && nice -n 19 blood check app --target $t > $w.check 2>&1; echo "$2 $n: check rc $?: $(grep -cE '^error|error\[' $w.check) errors: $(tail -1 $w.check | cut -c1-160)"); else echo "$2 $n: workspace failed: $(tail -2 $w.log | cut -c1-200)"; fi; done
