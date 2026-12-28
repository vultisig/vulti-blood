. SCRATCH/e94/env.sh; fk
for t in old new; do $t; echo "== $t $UI_REV $(git -C $BLOOD_SRC rev-parse --short HEAD)"
cd $BLOOD_SRC && blood build --std-store $BLOOD_STD_STORE; echo "std rc $?"
cd $E/cwd && $E/vb-pull/blood/ui_app/workspace.sh $E/ws-$t && cd $E/ws-$t && blood check app && blood build app.main --release -o $E/vulti-$t; echo "app rc $?"
$E/vb-pull/mac/ui-shell/bundle.sh --screens --no-files --exe $E/vulti-$t --out $E/$t --sign SIGNING-ID; echo "bundle rc $?"
done
up; cp -R $M/e90/cache-sys $E/cache-sys; BLOOD_CACHE_DIR=$E/cache-sys $V/mac/ui-probes/system/build.sh $BLOOD_SRC $E/sys; echo "sys rc $?"
