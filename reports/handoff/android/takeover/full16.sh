P=org.vulti.app; cd /data/local/tmp; am force-stop test.other; am start -W -n test.other/org.bloodlang.ui.T --es do put --es text "$(cat /data/data/$P/files/code0.txt)" >/dev/null; sleep 5; am start -W -n $P/com.vulti.app.MainActivity | grep Total; sleep 16; screencap -p y1.png
input tap 245 1314; sleep 8; input tap 360 1064; sleep 9
cd /data/local/tmp; input tap 360 1054; sleep 8; input tap 300 749; sleep 1; input text 'test%sphrase%snine%slamps'; input tap 300 879; sleep 1; input text 'first%stest%svault'; sleep 2; screencap -p z1.png; input tap 360 1029
for i in $(seq 90); do dumpsys window | grep mCurrentFocus | tail -1 | grep -q Biometric && break; sleep 1; done; sleep 4; input text 1234; input keyevent 66; sleep 25; screencap -p z2.png
