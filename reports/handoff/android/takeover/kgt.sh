# kgt.sh: past the lock screen by text, for the images of Android 12 and 16
A="timeout 60 /opt/vt/android-sdk/platform-tools/adb -s ${EMU:-emulator-5560}"
for i in 1 2 3 4 5 6; do $A shell 'dumpsys window' 2>/dev/null | grep -E 'isKeyguardShowing=|mShowingLockscreen=|KeyguardShowing=' | grep -q '=true' || { echo open; exit 0; }
$A shell 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 4; input text 1234; input keyevent 66; sleep 7'; done; echo "still locked"; exit 1
