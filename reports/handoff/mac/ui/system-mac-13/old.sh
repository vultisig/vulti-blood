. SCRATCH/mac3/e107/env.sh; cd $E/cwd
$E/vb-g/blood/ui_app/workspace.sh $E/ws-g; echo "workspace rc $?"; (cd $E/ws-g && nice -n 19 blood build app.main --release -o $E/vulti-g; echo "app rc $?")
for n in 'Vulti Blood' org.vulti com.vulti; do echo "$n: $(grep -aFo -- "$n" $E/vulti-g | wc -l | tr -d ' ')"; done
cd $E; python3 c.py old $E/vulti-g 12 10 > $E/log/c-old.txt 2>&1; echo OLDDONE
