. /home/user/wt/p.env; W=/tmp/claude-0/s/624822273889/scratchpad/inv; R=/tmp/claude-0/s/624822273889/scratchpad/regs
export BLOOD_KEEP_SYMS=1
calls(){ objdump -d --no-show-raw-insn $1 | grep -cE "(call|jmp) .*$2"; }
jc(){ objdump -d --no-show-raw-insn $1 | awk -v p="$2" '/^[0-9a-f]+ </{on=($0~p)} on&&/\tj[a-z]+ /&&!/\tjmp/{c++} /^[0-9a-f]+ </&&$0~p{f=1} END{print (f?c+0:"absent")}'; }
for w in fast; do
 if [ $w = stock ]; then B=blood; export BLOOD_CACHE_DIR=$W/cache; unset BLOOD_STD_STORE; else use $w; fi
 bd(){ (cd $1; rm -f $2; shift; o=$1; shift; env "${E[@]}" $B build . --release --symbols "$@" -o $o 2>&1 | grep -iE '^error|refus' | head -2 | cut -c1-200); }
 for mode in "cdylib" "cdylib RELEASE_CC=clang" "cdylib RELEASE_CC=libllvm" "cdylib --lto off" "cdylib --lto off, clang"; do
  E=(X=1); A="--emit cdylib"; case "$mode" in *=clang) E=(BLOOD_RELEASE_CC=clang);; *=libllvm) E=(BLOOD_RELEASE_CC=libllvm);; *"off, clang") E=(BLOOD_RELEASE_CC=clang); A="$A --lto off";; *off) A="$A --lto off";; esac
  bd $W/kw q.so $A; bd $W/un q.so $A; bd $W/m q.so $A; bd $W/frost0 q.so $A; bd $W/p2560 q.so $A; bd $W/sh q.so $A
  echo "$w | $mode | $(sha256sum $W/frost0/q.so | cut -c1-10) | wipe_plain $(calls $W/kw/q.so 'wipe_plain') wipe_slice $(calls $W/kw/q.so 'wipe_slice') | overwrite $(calls $W/un/q.so '<.*overwrite_stack[^+]*>$') | loop_mask $(jc $W/m/q.so '<loop_mask>|branchy.loop_mask\$') carry $(jc $W/m/q.so '<carry_chain>|branchy.carry_chain\$') | times_16 $(jc $W/frost0/q.so 'times_16') | minv $(jc $W/p2560/q.so 'p256.minv') | row $(calls $W/sh/q.so '\.(row|add_row)\$[^+]*>$')"
 done
done
