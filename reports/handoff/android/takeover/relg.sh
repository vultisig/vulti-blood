cd /root/work/rel269/android; export JAVA_HOME=$(dirname $(dirname $(readlink -f /usr/bin/java))) ANDROID_HOME=/opt/vt/android-sdk ANDROID_NDK_HOME=/opt/vt/android-sdk/ndk/29.0.14206865
for i in $(seq 25); do /root/work/dl/gr/gradle-9.9.2/bin/gradle --no-daemon -q --max-workers=2 :vault:assembleProfile > /root/work/log/gradle 2>&1 && break; grep -q "429\|Too Many\|disabled due to earlier" /root/work/log/gradle || break; echo "try $i: too many requests"; sleep 45; done
ls -la vault/build/outputs/apk/profile/; echo RELDONE
