#!/bin/sh
# The first look at arm64_32 on a Mac: what the watchOS SDK says, and the watch's core built, linked and looked at. Nothing is run: no Mac can.
#
#   watch/arm64-32-mac.sh <folder for the work> [sdk|core ...]        both, unless one is named
#
# sdk needs Xcode alone. core needs the compiler of vulti/targets-watch (847194a4) first in PATH, as `blood`, with BLOOD_STD_STORE at its own store.
# Every answer is a line that begins with "=". Send the whole output: a step that fails is an answer too.
set -u
here=$(cd "$(dirname "$0")" && pwd); root=$(dirname "$here"); mkdir -p "$1"; w=$(cd "$1" && pwd); shift; [ $# -gt 0 ] || set -- sdk core
T=arm64_32-apple-watchos10.4; sdk=$(xcrun --sdk watchos --show-sdk-path) || exit 1
echo "= $(xcodebuild -version | tr '\n' ' '), SDK $(xcrun --sdk watchos --show-sdk-version), $(xcrun --sdk watchos clang --version | head -1)"
for part in "$@"; do case $part in
sdk)
    echo "== 1. From which watchOS is the wait?"
    grep -rn -A12 -E 'os_sync_(wait_on_address|wait_on_address_with_timeout|wake_by_address_any|wake_by_address_all)\(' "$sdk/usr/include/os/os_sync_wait_on_address.h" | grep -E 'os_sync_[a-z_]+\(|size_t|uint64_t|flags' | sed 's/^/  /'
    grep -n -i -E 'watchos\(' "$sdk/usr/include/os/os_sync_wait_on_address.h" | sort -u -t: -k2 | sed 's/^/= /'
    # The compiler is asked as well: below that version its use is an error.
    printf '#include <os/os_sync_wait_on_address.h>\nint f(void *p) { return os_sync_wait_on_address(p, 0, 4, 0); }\n' > "$w/wait.c"
    for v in 10.0 10.3 10.4 11.0; do xcrun --sdk watchos clang -target arm64_32-apple-watchos$v -Werror=unguarded-availability -c "$w/wait.c" -o "$w/wait.o" 2> "$w/wait.txt" && echo "= wait, floor $v: taken" || echo "= wait, floor $v: refused, $(grep -m1 -E 'error' "$w/wait.txt" | sed 's/.*error: //')"; done
    echo "== 2. Records that the system fills: size and places on arm64_32, and on arm64 beside them"
    cat > "$w/sizes.c" <<'C'
#include <errno.h>
#include <pthread.h>
#include <setjmp.h>
#include <stddef.h>
#include <sys/types.h>
#include <time.h>
#define SAY(name, v) __asm__("\n#SAY " name " %c0" : : "i"((long)(v)))
void say(void) {
    SAY("void_p", sizeof(void *)); SAY("size_t", sizeof(size_t)); SAY("long", sizeof(long)); SAY("off_t", sizeof(off_t)); SAY("time_t", sizeof(time_t));
    SAY("clockid_t", sizeof(clockid_t)); SAY("CLOCK_MONOTONIC", CLOCK_MONOTONIC); SAY("CLOCK_UPTIME_RAW", CLOCK_UPTIME_RAW);
    SAY("timespec", sizeof(struct timespec)); SAY("timespec.align", _Alignof(struct timespec)); SAY("timespec.tv_sec", offsetof(struct timespec, tv_sec)); SAY("timespec.tv_nsec", offsetof(struct timespec, tv_nsec));
    SAY("tv_nsec", sizeof(((struct timespec *)0)->tv_nsec)); SAY("pthread_key_t", sizeof(pthread_key_t)); SAY("pthread_t", sizeof(pthread_t));
    SAY("pthread_mutex_t", sizeof(pthread_mutex_t)); SAY("pthread_cond_t", sizeof(pthread_cond_t)); SAY("pthread_attr_t", sizeof(pthread_attr_t));
    SAY("jmp_buf", sizeof(jmp_buf)); SAY("jmp_buf.align", _Alignof(jmp_buf)); SAY("sigjmp_buf", sizeof(sigjmp_buf)); SAY("errno", sizeof(errno));
}
C
    for t in $T arm64-apple-watchos26.0; do xcrun --sdk watchos clang -target "$t" -O1 -S "$w/sizes.c" -o "$w/sizes.s" && echo "= ${t%%-*}: $(sed -n 's/.*SAY //p' "$w/sizes.s" | awk '{ printf "%s %s; ", $1, $2 }')"; done
    echo "== 3. The machine clang takes for it by itself"
    echo "= $(echo 'int f(void) { return 0; }' | xcrun --sdk watchos clang -target $T -x c -S -emit-llvm -o - - | grep -E 'target datalayout|"target-cpu"' | sed -E 's/.*"target-cpu"="([^"]*)".*"target-features"="([^"]*)".*/cpu \1, \2/' | tr '\n' ' ')" ;;
core)
    echo "== 4. The library of the watch's calls alone"
    echo "= $(command -v blood), $(blood --version), $(shasum -a 256 "$(command -v blood)" | cut -c1-16)"
    rm -rf "$w/only"; python3 "$root/checks/watch/only.py" "$w/only" || exit 1
    for t in watchos-arm64_32 watchos-arm64; do
        # build.sh ends with an error after it has made this library: the C header still has every function.
        VB_BLOOD=0.0.27 "$root/mac/blood-ffi/build.sh" --target $t --with "$w/only" -o "$w/$t" > "$w/$t.log" 2>&1; a=$w/$t/libvulti_blood.a
        [ -s "$a" ] || { echo "= $t: NOT BUILT"; tail -15 "$w/$t.log"; continue; }
        triple=$T; [ $t = watchos-arm64_32 ] || triple=arm64-apple-watchos26.0
        echo "= $t: $(wc -c < "$a" | tr -d ' ') bytes; $(lipo -info "$a" 2>&1 | sed 's/.*: //'); $(xcrun ar -t "$a" | grep -vc SYMDEF) objects"
        otool -hv "$a" | awk '/MH_MAGIC/ { n[$1 " " $2 " " $3 " " $5]++ } END { for (k in n) print "=   " n[k] " objects: " k }'
        xcrun vtool -show-build "$a" 2>/dev/null | awk '/platform|minos/ { print $1, $2 }' | sort | uniq -c | sed 's/^ */=   /'
        # Apple's own archiver takes it, and a program links with every call in it.
        xcrun libtool -static -o "$w/$t.again.a" "$a" 2>&1 | head -5; [ -s "$w/$t.again.a" ] && echo "=   libtool: taken"
        calls=$(nm -g "$a" 2>/dev/null | awk '$2 == "T" && $3 ~ /^_(vb_mac_|vulti_blood_)/ { print $3 }' | sort -u)
        echo "int main(void) { return 0; }" > "$w/main.c"
        if xcrun --sdk watchos clang -target $triple "$w/main.c" $(for c in $calls; do printf ' -Wl,-u,%s' "$c"; done) "$a" -o "$w/$t.program" > "$w/$t.link" 2>&1
        then echo "=   linked: $(echo "$calls" | wc -l | tr -d ' ') calls, $(wc -c < "$w/$t.program" | tr -d ' ') bytes; $(otool -hv "$w/$t.program" | awk '/MH_MAGIC/ { print $1, $2, $3, $5 }')"; [ ! -s "$w/$t.link" ] || head -5 "$w/$t.link"
             echo "=   from the system: $(nm -u "$w/$t.program" | tr -d ' ' | tr '\n' ' ')"
        else echo "=   NOT LINKED"; head -20 "$w/$t.link"; fi
        # Instructions that an apple-s4 has not.
        echo "=   dot product or SHA-3 instructions: $(xcrun --sdk watchos otool -tV "$a" 2>/dev/null | grep -c -E '[[:space:]](sdot|udot|eor3|rax1|xar|bcax)[[:space:].]')"
    done
    [ ! -s "$w/watchos-arm64_32/libvulti_blood.a" ] || [ ! -s "$w/watchos-arm64/libvulti_blood.a" ] || { lipo -create "$w/watchos-arm64_32/libvulti_blood.a" "$w/watchos-arm64/libvulti_blood.a" -output "$w/both.a" && echo "= both slices in one: $(lipo -info "$w/both.a" | sed 's/.*: //')"; } ;;
*) echo "what is $part?" >&2; exit 2 ;;
esac; done
