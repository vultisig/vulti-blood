. SCRATCH/e101/env.sh; cd $E/cwd
which blood; blood --version
for t in vb vb-look; do echo "== $t"; $E/$t/blood/ui_app/workspace.sh $E/ws-$t; echo "workspace rc $?"; ls -l $E/ws-$t/shell/ui_keys/vendor/lib; (cd $E/ws-$t && blood build app.main --release -o $E/vulti-$t; echo "app rc $?"); done
$E/vb-look/mac/ui-shell/bundle.sh --screens --no-files --exe $E/vulti-vb-look --out $E/look --sign $SIGN --words DEV/Vulti/vulti/i18n/words; echo "bundle rc $?"
$E/vb/mac/ui-shell/helpers.sh --folder "Vulti Blood Screens" $E/helpers; echo "helpers rc $?"; uptime
