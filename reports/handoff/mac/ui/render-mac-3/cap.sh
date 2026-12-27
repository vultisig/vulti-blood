#!/bin/bash
# step 7: the same build with a cap of 60 pictures a second for spinners only
cd "$(dirname "$0")"; O=$PWD
until grep -q ^alldone2 films-state.txt; do sleep 5; done
export PATH=DEV/blood-out/upstream-0.0.23:$PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
python3 - <<'P'
p='src-new/pkg/ui/mac/system_mac.inc'; s=open(p).read(); a='    turn.repeatCount = HUGE_VALF;\n'; assert s.count(a)==1
open(p,'w').write(s.replace(a,a+'    if (!fills) turn.preferredFrameRateRange = CAFrameRateRangeMake(30, 60, 60);\n'))
P
mkdir -p cap; (cd src-new && blood build ui.frames.main --release -o $O/cap/ui-frames && blood build ui.first.main --release -o $O/cap/first) > cap-build.txt 2>&1
diff -u DEV/blood-fork-wt/render-3/pkg/ui/mac/system_mac.inc src-new/pkg/ui/mac/system_mac.inc > cap.diff
sed -e 's/cpu.txt/cpu-cap.txt/g; s/cpu-frames.txt/cpu-cap-frames.txt/g; s/for s in ring type spin push/for s in spin/' -e 's#c before \$b#c cap ./cap/ui-frames#' -e '/^for r in 1 2 3; do for sc/,/mem-spin.txt/d' cpu.sh > cpu-cap.sh; chmod +x cpu-cap.sh; ./cpu-cap.sh
sed -e 's/for r in 1 2 3/for r in 1 2 3/' -e 's/for s in ring push spin/for s in spin/' -e 's#^  idle; rec before.*#  idle; rec cap-$s-$r $O/cap/ui-frames $s#' instr.sh > instr-cap.sh; chmod +x instr-cap.sh; ./instr-cap.sh
./arc2 ./cap/first > film-first-cap.txt
echo capdone >> films-state.txt
