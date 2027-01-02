# bootn.sh AVD PORT: up with Android's slow-hardware settings, or said so. The first try writes them, as soon as a root shell answers; modules that did not mount: once more
cd /root/work; P="timeout 25 /opt/vt/android-sdk/platform-tools/adb -s emulator-$2"
for try in 1 2 3 4 5; do pkill -f "qemu-system.*-avd $1 "; sleep 3; rm -f avd/$1.avd/*.lock; (setsid nohup bash emun.sh $1 $2 > emu-$1.log 2>&1 &); new=
for i in $(seq 90); do sleep 10
 if [ ! -f avd/$1.slow ] && [ "$($P shell id -u 2>/dev/null | tr -d '\r')" ]; then $P root >/dev/null 2>&1; sleep 4; $P push img/local.prop /data/local.prop >/dev/null 2>&1 && $P shell 'chown root:root /data/local.prop; chmod 644 /data/local.prop; setprop ro.hw_timeout_multiplier 20; sync' && { touch avd/$1.slow; new=1; echo "try $try: slow settings written after $((i*10)) s"; }; fi
 [ "$($P shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "up, try $try, $((i*10)) s"; exit 0; }
 if [ $i -ge 18 ] && $P shell 'logcat -d -b all' 2>/dev/null | grep -q 'apexd.*Failed to activate packages'; then echo "try $try: modules missing"; break; fi
done; done; echo "not up"; exit 1
