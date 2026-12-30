# bun.sh A|B : bundle of sA/sB under its own name, signed as bundle.sh does, then once more without the hardened runtime so that the library with the events can be put in
. SCRATCH/mac3/e104/env.sh
o=$E/run$1; rm -rf $o; mkdir -p $o
$E/vb$1/mac/ui-shell/bundle.sh --screens --no-files --exe $E/s$1/vulti-ui --out $o --sign $SIGN --words DEV/Vulti/vulti/i18n/words > $o/bundle.log 2>&1; echo "bundle rc $?"
A="$o/Vulti Blood Ship.app"; mkdir $o/hard; cp -R "$A" $o/hard/
codesign --force --timestamp=none --sign $SIGN --entitlements "$o/Vulti Blood Ship.entitlements" "$A" 2>/dev/null; codesign --verify --deep --strict "$A" && echo whole
