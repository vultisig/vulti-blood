# crop.sh OUT CELLW COLS "name|sx sy|bx by|w h" ... : the same piece on both sides, in points; name = input state (light)
E=SCRATCH/mac3/e85; o=$1; cw=$2; cols=$3; shift 3; f=(); d=$(mktemp -d $E/crops/XXXX); i=0
for a in $@; do p=(${(s:|:)a}); n=$p[1]; s=(${=p[2]}); b=(${=p[3]}); z=(${=p[4]}); i=$((i+1))
 A=$E/ishots/sw/$n.png; B=$E/ishots/bl/$n.png; case $n in ref:*) m=${n#ref:}; A=DEV/Vulti/vulti-blood/reports/handoff/mac/ui/reference/$m.png; B=$E/shots/$m.png; n=$m;; esac
 $E/cropc $A $d/$(printf %02d $i)a-$n.png $s $z; $E/cropc $B $d/$(printf %02d $i)b-$n.png $b $z; done
$E/sheetc $o $cols $cw $d/*.png
