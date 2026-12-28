. SCRATCH/mac3/e107/env.sh; cd $E/cwd
$E/vb-f/blood/ui_app/workspace.sh $E/ws-f; echo "workspace rc $?"; (cd $E/ws-f && nice -n 19 blood build app.main --release -o $E/vulti-f; echo "app rc $?")
for n in 'Vulti Blood' org.vulti com.vulti; do echo "$n: $(grep -aFo -- "$n" $E/vulti-f | wc -l | tr -d ' ')"; done
rm -rf $E/walk-f $E/walk-fw
nice -n 19 $E/sb deny-keys sh $E/vb/blood/ui_app/walk.sh $E/vulti-f $E/walk-f; echo "walk, one program: rc $?"
nice -n 19 $E/sb deny-keys sh $E/vb/blood/ui_app/walk.sh "$E/fw/Frame Probe 107.app/Contents/MacOS/vulti-blood" $E/walk-fw; echo "walk, Frameworks form: rc $?"; uptime; echo WALKSDONE
