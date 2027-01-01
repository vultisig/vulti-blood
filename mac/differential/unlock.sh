#!/bin/sh
# What an unlock with 1,000 and 10,000 logins takes in the core alone (speed/unlock.c), by the number of threads. Test data alone, made where it runs.
#   mac/differential/unlock.sh phone    on the Android phone that adb has: arm64, no app. Needs ANDROID_NDK_HOME. Nothing is installed, and its folder goes at the end.
#   mac/differential/unlock.sh here     on this machine
# CORE: a folder of mac/blood-ffi/build.sh for it, if there is one already; one of other sources or by another compiler is refused. Keep the phone awake, cool and not charging fast: a hot one is slower.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); where=${1:-here}; t=$root/target/unlock-$where; mkdir -p "$t"; core=${CORE:-$t/core}
case $where in
    phone) cc=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android31-clang) more="-lm -ldl" target="--target android-arm64" ;;
    here) cc=cc more="-lm -ldl -lpthread" target= ;;
    *) echo "unlock: phone or here" >&2; exit 2 ;;
esac
b=$root/mac/blood-ffi/build.sh
[ -n "${CORE:-}" ] || "$b" --is-fresh "$core" || "$b" $target -o "$core" | tail -1
"$b" --is-fresh "$core"
"$cc" -O2 -Wall -Wextra -I"$core" "$here/speed/unlock.c" "$core/libvulti_blood.a" -o "$t/unlock" $more
cat > "$t/all.sh" <<'L'
set -e
cd "$(dirname "$0")"
n=$( (nproc || sysctl -n hw.ncpu) 2>/dev/null )
echo "$n cores: $(for i in /sys/devices/system/cpu/cpu*/cpufreq/cpuinfo_max_freq; do [ ! -r "$i" ] || cat "$i"; done | sort -n | uniq -c | tr -s ' \n' ' ')"
for l in 1000 10000; do
    ./unlock make data $l
    for k in 1 2 4 6 $((n - 1)) $n; do
        [ $k -ge 1 ] && [ $k -le $n ] || continue
        case " $done_ " in *" $l/$k "*) continue ;; esac; done_="$done_ $l/$k"
        printf '%2d threads ' $k; BLOOD_THREADS=$k ./unlock open data $([ $l = 1000 ] && echo 7 || echo 3)
    done
    # One thread on the slowest and on the fastest core, where they are told apart.
    if [ $l = 1000 ] && taskset 1 true 2>/dev/null; then
        for c in 0 $((n - 1)); do printf 'core %d alone ' $c; BLOOD_THREADS=1 taskset $(printf %x $((1 << c))) ./unlock open data 3; done
    fi
done
rm -f data
L
if [ "$where" = here ]; then done_= sh "$t/all.sh"; exit; fi
d=/data/local/tmp/vb-unlock; trap 'adb shell rm -rf $d' EXIT
adb shell "rm -rf $d; mkdir -p $d"; adb push "$t/unlock" "$t/all.sh" $d/ > /dev/null
echo "$(adb shell getprop ro.product.model | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r')"
adb shell "chmod 755 $d/unlock; done_= sh $d/all.sh"
