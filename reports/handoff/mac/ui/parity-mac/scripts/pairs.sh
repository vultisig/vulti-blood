# pairs.sh OUT cellwidth look[-small] states... : Swift left, Blood right
E=SCRATCH/mac3/e85; R=DEV/Vulti/vulti-blood/reports/handoff/mac/ui/reference; o=$1; w=$2; s=$3; shift 3; f=(); for x in $@; do f+=($R/$x-$s.png $E/shots/$x-$s.png); done; $E/sheetc $o ${COLS_:-4} $w $f
