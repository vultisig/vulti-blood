# every round in turn; those that take the keys for real only while nobody is at the Mac
E=SCRATCH/e94; export KIT=kitb DK_EV=1
idle(){ ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{printf "%d",$NF/1e9; exit}'; }
job(){ case $1 in
 told) DK_STEAL=$(($4+10)) TAG=-told zsh $E/round.sh $2 $3 $4 asis none;;
 raw) DK_RAW=1 TAG=-raw zsh $E/round.sh $2 $3 $4 asis none;;
 real) TAG=-real zsh $E/round.sh $2 $3 $4 front panel;;
 check) $E/sys/sysprobe check > $E/dk/check-$4.txt 2>&1; tail -2 $E/dk/check-$4.txt;; esac }
A=(); for n in 1 2 3 4; do for t in old new; do A+=("told $t pulls $n"); done; done; A+=("told old taps 1" "told new taps 1")
for n in 1 2 3 4; do for t in old new; do A+=("raw $t pulls $n"); done; done; A+=("raw old taps 1" "raw new taps 1")
B=("check new - 1" "check new - 2" "real old taps 1" "real new taps 1"); for n in 1 2 3 4; do for t in old new; do B+=("real $t pulls $n"); done; done
touch $E/done.txt; for x in "${(@f)$(cat $E/done.txt)}"; do A=("${(@)A:#$x}"); B=("${(@)B:#$x}"); done; echo "to do: ${#A} and ${#B}"
while [ ${#A} -gt 0 ] || [ ${#B} -gt 0 ]; do
 [ -f $E/stop ] && { echo stopped; exit; }
 if [ ${#B} -gt 0 ] && [ $(idle) -gt 120 ]; then echo "$(date +%T) ${B[1]}"; job ${=B[1]}; echo "${B[1]}" >> $E/done.txt; shift B
 elif [ ${#A} -gt 0 ]; then echo "$(date +%T) ${A[1]}"; job ${=A[1]}; echo "${A[1]}" >> $E/done.txt; shift A
 else sleep 10; fi; done; echo "$(date +%T) all done"
