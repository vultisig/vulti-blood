#!/bin/zsh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; A2=/Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-a2; cd $S
$S/probe/build.sh $A2 $S/pr; echo pr $?
TC=$S/tc-blood-ssl/linked.a $S/probe/build.sh $A2 $S/prl; echo prl $?
RUST=/Users/dev/Dev/Vulti/worktrees/mac/baseline $S/probe/build.sh $A2 $S/prr; echo prr $?
TC=$S/keep/libtailcat_macos.go.a $S/probe/build.sh $A2 $S/prg; echo prg $?
$S/bt.sh; echo ALLBUILDS
