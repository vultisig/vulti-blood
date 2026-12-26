#!/bin/zsh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; A2=/Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-a2; cd $S
$S/build-app.sh $S/b1.log
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$S/dd/Build/Products/Release/Vulti Blood.app"
$S/probe/build.sh $A2 $S/pr; echo pr $?
TC=$S/tc-blood-ssl/linked.a $S/probe/build.sh $A2 $S/prl; echo prl $?
TC=$S/keep/libtailcat_macos.go.a $S/probe/build.sh $A2 $S/prg; echo prg $?
RUST=/Users/dev/Dev/Vulti/worktrees/mac/baseline $S/probe/build.sh $A2 $S/prr; echo prr $?
$S/bt.sh; echo ALLBUILDS
