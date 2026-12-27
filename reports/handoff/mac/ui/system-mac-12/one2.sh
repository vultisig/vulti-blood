. SCRATCH/e103/env.sh; pin; cd $E/cwd
rm -rf $E/one2; $E/vb-look/mac/ext/one/build.sh $E/one2 mac; echo "one rc $?"
$E/vb-look/mac/ui-shell/bundle.sh --screens --no-files --exe $E/one2/vulti-app --library $E/one2/libvulti_blood.dylib --out $E/fw2 --sign $SIGN --words $W; echo "bundle rc $?"
F="$E/fw2/Vulti Blood Stuck.app"; echo "-- hardened, whole, as bundle.sh made it"; VULTI_ARGS="$(printf 'plain\t%s' $E/log/plain.png)" "$F/Contents/MacOS/vulti-blood"; echo "rc $?"; file $E/log/plain.png
rm -rf $E/fw-dk; mkdir -p $E/fw-dk; cp -R "$F" $E/fw-dk/; A="$E/fw-dk/Vulti Blood Stuck.app"
codesign --force --timestamp=none --sign $SIGN "$A/Contents/Frameworks/libvulti_blood.dylib"; codesign --force --timestamp=none --sign $SIGN --entitlements "$E/fw2/Vulti Blood Stuck.entitlements" "$A"
D="$A/Contents/PlugIns/VultiSafari.appex/Contents/MacOS"; mkdir -p "$D"; cp $E/client "$D/VultiSafari"; codesign --force --timestamp=none --sign $SIGN --identifier org.vulti.blood.stuck.safari --entitlements $E/client.ent "$D/VultiSafari"
