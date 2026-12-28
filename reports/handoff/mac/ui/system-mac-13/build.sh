. SCRATCH/mac3/e107/env.sh; cd $E/cwd; which blood; blood --version; echo "toolkit $(git -C $BLOOD_SRC rev-parse --short=8 HEAD), main $(git -C $E/vb rev-parse --short=8 HEAD)"
(cd $BLOOD_SRC && blood build --std-store $BLOOD_STD_STORE); echo "std rc $?"
$E/vb/blood/ui_app/workspace.sh $E/ws-vb; echo "workspace rc $?"; (cd $E/ws-vb && blood build app.main --release -o $E/vulti-vb; echo "app rc $?")
$E/vb/mac/ui-shell/helpers.sh --folder "Vulti Blood Screens" $E/helpers; echo "helpers rc $?"
$E/vb/mac/ui-shell/bundle.sh --screens --exe $E/vulti-vb --out $E/owner --sign $SIGN --words $W --helper $E/helpers/vulti-mcp --helper $E/helpers/vulti-native-host; echo "owner bundle rc $?"
rm -rf $E/one; $E/vb-f/mac/ext/one/build.sh $E/one mac; echo "one rc $?"
$E/vb-f/mac/ui-shell/bundle.sh --screens --no-files --exe $E/one/vulti-app --library $E/one/libvulti_blood.dylib --out $E/fw --sign $SIGN --words $W; echo "fw bundle rc $?"; uptime; echo ALLDONE
