# smoke.sh <tag>: the clone as it stands under a name of its own, signed, started over a copy of the made-up vault, unlocked with the picture; ends by pid
. SCRATCH/e100/env.sh
o=$E/smoke/$1; rm -rf $o; mkdir -p $o; cp -R ${SV:-$V} $o/vb; cd $o/vb
sed -i '' -e 's/Vulti Blood Screens/Vulti Blood Size/g' -e 's/vulti\.blood\.screens/vulti.blood.size/g' blood/ui_app/core/own_name.blood
cd $E/cwd; nice -n 19 $o/vb/mac/ui-shell/app.sh $o/a 2>&1 | tail -1
$o/vb/mac/ui-shell/bundle.sh --screens --no-files --exe $o/a/vulti-ui --out $o --sign $SIGN --words DEV/vulti/i18n/words > $o/bundle.log 2>&1; echo "bundle rc $?"
A="$o/Vulti Blood Size.app"; codesign --verify --deep --strict "$A" && echo "signed whole"
codesign --force --timestamp=none --sign $SIGN --entitlements "$o/Vulti Blood Size.entitlements" "$A" 2>/dev/null
rm -rf $o/w; cp -R $E/w0 $o/w; cp ${DK:-$E/dk/open.txt} $o/dk.txt
export BLOOD_UI_TEST_PASTEBOARD=org.vulti.blood.size.test
DYLD_INSERT_LIBRARIES=$E/kit.dylib DRAGKIT=$o/dk.txt "$A/Contents/MacOS/vulti-blood" window $o/w > $o/out.txt 2>&1 & p=$!
i=0; while kill -0 $p 2>/dev/null; do sleep 0.5; i=$((i+1)); [ $i -ge 120 ] && { echo "ended by pid $p"; kill $p; break; }; done; wait $p; echo "exit $?"
sed -n '/== opened/,$p' $o/out.txt | cut -c1-140 | head -${2:-25}
rm -rf $o/vb $o/a/ws; defaults delete org.vulti.blood.size 2>/dev/null
