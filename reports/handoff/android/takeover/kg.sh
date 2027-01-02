# kg.sh: past the lock screen, and sure of it
A="timeout 60 /opt/vt/android-sdk/platform-tools/adb -s ${EMU:-emulator-5560}"
timeout 20 /opt/vt/android-sdk/platform-tools/adb -s emulator-5560 get-state >/dev/null || { echo 'no emulator'; exit 1; }
timeout 20 /opt/vt/android-sdk/platform-tools/adb -s emulator-5560 shell service check window | grep -q ": found" || { echo "android is not up"; exit 1; }
for i in 1 2 3 4 5; do $A shell 'dumpsys window' 2>/dev/null | grep isKeyguardShowing= | tail -1 | grep -q true || { echo open; exit 0; }
$A shell 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 5; input keyevent 67 67 67 67 67 67; input tap 177 768; sleep 1; input tap 360 768; sleep 1; input tap 541 768; sleep 1; input tap 177 936; sleep 1; input tap 541 1270; sleep 9'; done; echo "still locked"; exit 1
