. SCRATCH/e103/env.sh; cd $E/cwd; which blood; blood --version; pin
for t in vb vb-look; do echo "== $t, toolkit $(git -C $BLOOD_SRC rev-parse --short HEAD)"; $E/$t/blood/ui_app/workspace.sh $E/ws-$t; echo "workspace rc $?"; (cd $E/ws-$t && blood build app.main --release -o $E/vulti-$t; echo "app rc $?"); done
$E/vb-look/mac/ui-shell/bundle.sh --screens --no-files --exe $E/vulti-vb-look --out $E/look --sign $SIGN --words $W; echo "bundle rc $?"
$E/vb/mac/ui-shell/helpers.sh --folder "Vulti Blood Screens" $E/helpers; echo "helpers rc $?"
new; echo "== toolkit $(git -C $BLOOD_SRC rev-parse --short HEAD)"; (cd $BLOOD_SRC && blood build --std-store $BLOOD_STD_STORE); echo "std rc $?"
$E/vb-look/blood/ui_app/workspace.sh $E/ws-new; echo "workspace rc $?"; (cd $E/ws-new && blood build app.main --release -o $E/vulti-new; echo "app rc $?")
$E/vb-look/mac/ui-shell/bundle.sh --screens --no-files --exe $E/vulti-new --out $E/new --sign $SIGN --words $W; echo "bundle rc $?"; uptime
