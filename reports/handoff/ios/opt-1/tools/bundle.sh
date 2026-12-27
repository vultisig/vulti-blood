#!/bin/sh
# usage: bundle.sh BIN APPDIR  -> makes APPDIR/VB.app, ad-hoc signed, id org.vulti.blood.opt
set -eu
S=/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt
rm -rf $2/VB.app; mkdir -p $2/VB.app
cp $1 $2/VB.app/VB
sed -e 's/org.vulti.blood.redpreview/org.vulti.blood.opt/' -e 's/Vulti Blood Probe App/Vulti Blood Opt/' $S/a/VB.app/Info.plist > $2/VB.app/Info.plist
codesign -s - --force $2/VB.app >/dev/null 2>&1
