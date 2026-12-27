# ub.sh <rounds> <size> <tag>... : unlocking alone, the programs in turn over one made-up vault; ms (as compare.sh reckons it), instructions and cycles of the opening device
. SCRATCH/e100/env.sh; export VULTI_THREADS=1
n=$1 z=$2; shift 2; S=$V/blood/ui_app/scripts/compare; U=$E/ub/$z; first=$E/b/base/vulti-ui
walk() { d=$1; who=$2; script=$3; VULTI_TIMES=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=$who /usr/bin/time -l perl -e 'alarm shift; exec @ARGV or die' 300 $app walk $d/$who $script; }
if [ ! -d $U/A ]; then mkdir -p $U/x $U/link $U/A $U/B; for f in $S/*.txt; do sed "s/COUNT/$z/g; s/MORE/$((z+1))/g" $f > $U/$(basename $f); done
  sed -i '' '/^sleep	6/,$d' $U/A.txt
  app=$first; walk $U A $U/makeA.txt > $U/makeA.log 2>&1 & a=$!; walk $U B $U/makeB.txt > $U/makeB.log 2>&1 & wait; grep -h '^FAIL' $U/make?.log; fi
r=1; while [ $r -le $n ]; do for t in "$@"; do app=$E/b/$t/vulti-ui; d=$U/run; rm -rf $d; mkdir -p $d/x $d/link; cp -R $U/A $U/B $d/
  l=$(uptime | sed 's/.*averages: //; s/[ ,].*//')
  walk $d B $U/B.txt > $d/B.log 2>&1 & b=$!; walk $d A $U/A.txt > $d/A.log 2>&1; kill $(pgrep -P $b) 2>/dev/null; pkill -P $b 2>/dev/null; wait $b 2>/dev/null
  an=$(awk -F'\t' '$1=="time"&&$2=="answered"{print $5}' $d/B.log)
  awk -F'\t' -v an=$an -v t=$t -v z=$z -v l=$l '$2~/^unlock 1/{one=$4} $2~/^unlock 2/{two=$5+$3-an; set=$6-an} /instructions retired/{split($0,a," "); i=a[1]} /cycles elapsed/{split($0,a," "); c=a[1]} /^FAIL/{print "FAIL"} END{printf "%s\t%s\t%s\t%.3f\t%.3f\t%.1f\t%.1f\n",z,t,l,(one+two)/1000,set/1000,i/1e6,c/1e6}' $d/A.log
 done; r=$((r+1)); done
