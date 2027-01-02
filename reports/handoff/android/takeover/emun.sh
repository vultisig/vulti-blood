# emun.sh AVD PORT [CAMERA]: another emulator beside the first
. /opt/vt/env.sh; S=/opt/vt/android-sdk; export ANDROID_SDK_ROOT=$S ANDROID_AVD_HOME=/root/work/avd ANDROID_I_WANT_MY_TCG=yes
exec $S/emulator/emulator -avd $1 -port $2 -no-window -no-audio -no-boot-anim -accel off -gpu swiftshader_indirect -no-metrics -netdelay none -netspeed full -camera-back ${3:-none} -camera-front none -no-snapshot
