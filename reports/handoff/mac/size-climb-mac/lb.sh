# lb.sh <rounds> <size> <tag>... : after unlocking, the steps of compare.sh that work on the list, thirty times over; one line a step
. SCRATCH/e100/env.sh; export VULTI_THREADS=1
n=$1 z=$2; shift 2; S=$V/blood/ui_app/scripts/compare; U=$E/ub/$z
{ cat $U/A.txt; echo 'sleep	6'; i=0; while [ $i -lt 30 ]; do sed -n '/open one letter/,/wheel in All/p' $S/A.txt; i=$((i+1)); done; } > $U/L.txt
r=1; while [ $r -le $n ]; do for t in "$@"; do app=$E/b/$t/vulti-ui; d=$U/run; rm -rf $d; mkdir -p $d/x $d/link; cp -R $U/A $U/B $d/
  w() { VULTI_TIMES=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=$1 perl -e 'alarm shift; exec @ARGV or die' 300 $app walk $d/$1 $2; }
  w B $U/B.txt > $d/B.log 2>&1 & b=$!; w A $U/L.txt > $d/A.log 2>&1; pkill -P $b 2>/dev/null; wait $b 2>/dev/null
  awk -F'\t' -v t=$t -v z=$z '$1=="time"&&/list:|search:/{print z "\t" t "\t" $2 "\t" $3/1000 "\t" $4/1000}' $d/A.log
 done; r=$((r+1)); done
