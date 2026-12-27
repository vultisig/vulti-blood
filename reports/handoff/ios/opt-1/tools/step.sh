#!/bin/sh
# usage: step.sh NAME ARCHIVE "CFLAGS" "LDFLAGS" ["POST strip cmd or -"]  -> steps/NAME/{app.bin,VB.app,sizes.txt}
set -eu
S=/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt; N=$1; D=$S/steps/$N; mkdir -p $D
$S/build_host.sh $D/app.bin "$2" "$3" "$4 -Wl,-map,$D/map.txt" ${MAINM:-} > $D/link.log 2>&1 || { cat $D/link.log; exit 1; }
cp $D/app.bin $D/ship.bin
[ "${5:--}" = "-" ] || $5 $D/ship.bin
cp $D/app.bin $D/x.bin; strip -x $D/x.bin 2>/dev/null
$S/bundle.sh $D/ship.bin $D
(cd $D && rm -f VB.zip && zip -9 -r -q VB.zip VB.app)
B=$(stat -f %z $D/app.bin); X=$(stat -f %z $D/x.bin); SH=$(stat -f %z $D/VB.app/VB); A=$(find $D/VB.app -type f -exec stat -f %z {} + | awk '{s+=$1} END{print s}'); Z=$(stat -f %z $D/VB.zip)
echo "$N,as_linked=$B,strip_x=$X,shipped_signed=$SH,app=$A,zip9=$Z" | tee $D/sizes.txt
