#!/bin/zsh
# bt.sh: the two timing builds (switch off as the baseline, switch on as this build)
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
export APP_NAME="Vulti Blood" BUNDLE_ID=org.vulti.blood
$T/build.sh $S/tw $S/baseline-time/off1; echo "rc off $?"
$T/build.sh $S/tw $S/baseline-time/on1 on; echo "rc on $?"
