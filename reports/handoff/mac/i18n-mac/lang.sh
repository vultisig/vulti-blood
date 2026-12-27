# lang.sh LANGUAGE : the packed bundle in that language, by this program's own AppleLanguages (its own settings, taken away after); pictures of its window alone
E=SCRATCH/e94; l=$1; A="$E/i18n-dk/Vulti Blood Pull.app"; cd $E/cwd; mkdir -p $E/pics
[ -d $E/i18n-dk ] || { mkdir $E/i18n-dk; cp -R "$E/i18n/Vulti Blood Pull.app" $E/i18n-dk/; codesign --force --timestamp=none --sign SIGNING-ID --entitlements "$E/i18n/Vulti Blood Pull.entitlements" "$A"; }
rm -rf $E/w-l; cp -R $E/w0 $E/w-l; defaults write org.vulti.blood.pull AppleLanguages -array $l
DYLD_INSERT_LIBRARIES=$E/kitl.dylib DK_TONGUE=$E/w-l/tongue DRAGKIT=$E/dk/lang-$l.txt "$A/Contents/MacOS/vulti-blood" window $E/w-l > $E/dk/lang-$l.out 2>&1 & p=$!
for m in home settings; do until grep -q "mark $m " $E/dk/lang-$l.out; do sleep 0.3; kill -0 $p 2>/dev/null || break 2; done; sleep 1; perl -e 'alarm 8; exec @ARGV' $E/../e69/still $p $E/pics/$l-$m.png; done
wait $p; echo "exit $?"; defaults delete org.vulti.blood.pull; rm -rf $E/w-l
