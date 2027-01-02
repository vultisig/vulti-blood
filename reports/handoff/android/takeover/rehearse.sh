# rehearse.sh: helpers for the update in place, on the emulator with its network cut
cd /root/work; export KEEP=1; A="timeout 170 /opt/vt/android-sdk/platform-tools/adb -s ${EMU:-emulator-5560}"; R=/data/data/org.vulti.app
[ "$($A shell settings get global airplane_mode_on | tr -d '\r')" = 1 ] || { echo network; exit 1; }
maker() { # OP VAULTS PROMPTS
 bash ${KGS:-look/kg.sh} >/dev/null; $A shell "rm -f $R/files/maker.txt; am force-stop org.vulti.app; am start -W -n org.vulti.app/com.vulti.app.Maker --es op $1 --ei vaults $2 | grep Total"
 for k in $(seq $3); do bash apk/ppin.sh; done
 for i in $(seq ${LONG:-40}); do $A shell "cat $R/files/maker.txt 2>/dev/null" | grep -q 'DONE\|FAILED' && break; sleep 4; done; $A shell "cat $R/files/maker.txt"; }
store() { $A shell "cd $R/no_backup/vulti && find . -type f | sort | xargs sha256sum" > $1; wc -l < $1; }
