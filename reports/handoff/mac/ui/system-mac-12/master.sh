# every round in turn; those that take the keys for real only while nobody is at the Mac
E=SCRATCH/e103; export KIT=kitb DK_EV=1
idle(){ ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{printf "%d",$NF/1e9; exit}'; }
job(){ case $1 in raw) DK_RAW=1 TAG=-raw zsh $E/round.sh $2 $3 $4 asis none;; real) TAG=-real zsh $E/round.sh $2 $3 $4 front panel;; esac }
A=("raw pull pulls 1" "raw pull pulls 2" "raw pull pulls 3" "raw pull pulls 4" "raw pull taps 1"); B=("real pull taps 1" "real pull pulls 1" "real pull pulls 2" "real pull pulls 3" "real pull pulls 4")
touch $E/done.txt; for x in "${(@f)$(cat $E/done.txt)}"; do A=("${(@)A:#$x}"); B=("${(@)B:#$x}"); done
while [ ${#A} -gt 0 ] || [ ${#B} -gt 0 ]; do
 if [ ${#B} -gt 0 ] && [ $(idle) -gt 120 ]; then echo "$(date +%T) ${B[1]}"; job ${=B[1]}; echo "${B[1]}" >> $E/done.txt; shift B
 elif [ ${#A} -gt 0 ]; then echo "$(date +%T) ${A[1]}"; job ${=A[1]}; echo "${A[1]}" >> $E/done.txt; shift A
 else sleep 10; fi; done; echo "$(date +%T) all done"
