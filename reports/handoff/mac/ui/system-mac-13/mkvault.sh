# a made-up vault, by the walk of the copy in its Frameworks form (its arguments as a program has them)
. SCRATCH/mac3/e107/env.sh; cd $E/cwd
rm -rf $E/v-ref; mkdir $E/v-ref; B="$E/fw/Frame Probe 107.app/Contents/MacOS/vulti-blood"; V=$E/v-ref
grep -v '^shot\|^axout\|^tree\|^end' $E/vb/reports/handoff/mac/first-build-probe-3/scripts/create.txt | sed "s#SCRATCH/mac3/a3/xfer#$V#" > $E/mk/create.txt
printf '%s' 'Tin-kettle 47 moss' > $V/pw; printf '%s' 'wren by the gate 9' > $V/note
{ printf 'nav\tadd\nsleep\t0.6\ntype\t#0\tamber.example\ntype\t#1\tada@mail.example\ntypefile\t#2\tpw\ntypefile\t#3\tnote\npress\tSave\nwaitentries\t1\t8\nwaitquick\t10\nsleep\t0.6\nrows\nstate\nend\n'; } > $E/mk/add.txt
grep -v '^end' $E/mk/create.txt > $E/mk/all.txt; cat $E/mk/add.txt >> $E/mk/all.txt
"$B" plain $V/42-totp.png; echo "plain rc $?"; file $V/42-totp.png
time $E/sb deny-keys "$B" walk $V $E/mk/all.txt; echo "walk rc $?"; ls -la $V
