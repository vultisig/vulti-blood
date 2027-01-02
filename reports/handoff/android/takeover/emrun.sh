# emrun.sh SCRIPT SECONDS [VAR=x ...]: a script on the device in the background; its output once it says FINISHED
cd /root/work; A="timeout 60 /opt/vt/android-sdk/platform-tools/adb -s ${EMU:-emulator-5560}"; f=$1; s=$2; shift 2; $A push $f /data/local/tmp/run-$(basename $f) > /dev/null; $A shell "rm -f /data/local/tmp/run.out; cd /data/local/tmp; $* nohup sh -c 'sh run-$(basename $f); echo FINISHED' > run.out 2>&1 &"
for i in $(seq $((s/8))); do sleep 8; o=$($A shell cat /data/local/tmp/run.out 2>/dev/null); case "$o" in *FINISHED*) break;; esac; done; echo "$o"
