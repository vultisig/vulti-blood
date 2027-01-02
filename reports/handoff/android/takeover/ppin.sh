#!/bin/bash
# ppin.sh: 1234 into Android's own prompt once it is in front and has been for some seconds; again if it is still there
A=/opt/vt/android-sdk/platform-tools/adb; up() { timeout 20 $A shell 'dumpsys window | grep mCurrentFocus | tail -1' | grep -q Biometric; }
n=0; for i in $(seq 12); do up && n=$((n+1)) || n=0; [ $n = 2 ] && break; sleep 2; done; [ $n = 2 ] || { echo "no prompt"; exit; }
for k in 1 2 3; do timeout 40 $A shell 'input text 1234; sleep 1; input keyevent 66'; for i in 1 2 3 4 5; do sleep 3; up || { echo passed; exit; }; done; done; echo "still there"
