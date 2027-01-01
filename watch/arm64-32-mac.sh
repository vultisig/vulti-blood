#!/bin/sh
# The first look at arm64_32 on a Mac: what the watchOS SDK says, and the watch's core built, linked and looked at. Nothing is run: no Mac can.
#
#   watch/arm64-32-mac.sh <folder for the work> [sdk|core ...]        both, unless one is named
#
# sdk needs Xcode alone. core needs the compiler of vulti/targets-watch (826127a6) first in PATH, as `blood`, with BLOOD_STD_STORE at its own store.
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
    # One at a time: a name that watchOS has not says "none" and loses no other.
    # The headers that this SDK has; one that it has not is said and left out (watchOS has no sys/random.h).
    : > "$w/head.h"
    for h in dirent.h dlfcn.h sys/time.h sys/event.h errno.h pthread.h setjmp.h signal.h stddef.h stdint.h stdio.h time.h unistd.h sys/mman.h sys/random.h sys/resource.h sys/stat.h sys/sysctl.h sys/types.h sys/ucontext.h os/os_sync_wait_on_address.h; do
        echo "#include <$h>" > "$w/one.c"
        if xcrun --sdk watchos clang -target $T -fsyntax-only "$w/one.c" > "$w/one.txt" 2>&1; then echo "#include <$h>" >> "$w/head.h"; else echo "= no header $h: $(grep -m1 error "$w/one.txt" | sed 's/.*error: //')"; fi
    done
    echo '#define AT(t, f) offsetof(t, f)' >> "$w/head.h"
    cat > "$w/ask" <<'C'
void_p sizeof(void *)
rlim_t sizeof(rlim_t)
rlimit.rlim_max AT(struct rlimit, rlim_max)
timeval sizeof(struct timeval)
timeval.tv_usec AT(struct timeval, tv_usec)
suseconds_t sizeof(suseconds_t)
kevent64_s sizeof(struct kevent64_s)
kevent64_s.data AT(struct kevent64_s, data)
kevent64_s.ext AT(struct kevent64_s, ext)
size_t sizeof(size_t)
long sizeof(long)
off_t sizeof(off_t)
time_t sizeof(time_t)
clockid_t sizeof(clockid_t)
CLOCK_MONOTONIC CLOCK_MONOTONIC
CLOCK_UPTIME_RAW CLOCK_UPTIME_RAW
timespec sizeof(struct timespec)
timespec.align _Alignof(struct timespec)
timespec.tv_nsec AT(struct timespec, tv_nsec)
tv_nsec sizeof(((struct timespec *)0)->tv_nsec)
pthread_key_t sizeof(pthread_key_t)
pthread_t sizeof(pthread_t)
pthread_mutex_t sizeof(pthread_mutex_t)
pthread_cond_t sizeof(pthread_cond_t)
pthread_attr_t sizeof(pthread_attr_t)
jmp_buf sizeof(jmp_buf)
jmp_buf.align _Alignof(jmp_buf)
sigjmp_buf sizeof(sigjmp_buf)
errno sizeof(errno)
stat sizeof(struct stat)
stat.st_mode AT(struct stat, st_mode)
stat.st_ino AT(struct stat, st_ino)
stat.st_size AT(struct stat, st_size)
stat.st_mtimespec AT(struct stat, st_mtimespec)
dirent sizeof(struct dirent)
dirent.d_reclen AT(struct dirent, d_reclen)
dirent.d_type AT(struct dirent, d_type)
dirent.d_name AT(struct dirent, d_name)
rlimit sizeof(struct rlimit)
sigset_t sizeof(sigset_t)
sigaction sizeof(struct sigaction)
sigaction.sa_mask AT(struct sigaction, sa_mask)
sigaction.sa_flags AT(struct sigaction, sa_flags)
stack_t sizeof(stack_t)
stack_t.ss_size AT(stack_t, ss_size)
stack_t.ss_flags AT(stack_t, ss_flags)
SIGSTKSZ SIGSTKSZ
siginfo_t.si_addr AT(siginfo_t, si_addr)
ucontext_t sizeof(ucontext_t)
ucontext_t.uc_mcontext AT(ucontext_t, uc_mcontext)
mcontext sizeof(*((ucontext_t *)0)->uc_mcontext)
mcontext.__ss AT(__typeof__(*((ucontext_t *)0)->uc_mcontext), __ss)
thread_state sizeof(((ucontext_t *)0)->uc_mcontext->__ss)
mcontext.fp AT(__typeof__(*((ucontext_t *)0)->uc_mcontext), __ss.__fp)
mcontext.lr AT(__typeof__(*((ucontext_t *)0)->uc_mcontext), __ss.__lr)
mcontext.sp AT(__typeof__(*((ucontext_t *)0)->uc_mcontext), __ss.__sp)
mcontext.pc AT(__typeof__(*((ucontext_t *)0)->uc_mcontext), __ss.__pc)
C
    for t in $T arm64-apple-watchos26.0; do
        printf '= %s:' "${t%%-*}"
        while read -r name what; do
            printf '#include "head.h"\nvoid say(void) { __asm__("\\n#SAY %%c0" : : "i"((long)(%s))); }\n' "$what" > "$w/one.c"
            v=$(xcrun --sdk watchos clang -target "$t" -w -O1 -S "$w/one.c" -o - 2> /dev/null < /dev/null | sed -n 's/.*SAY //p' | tr -d '#'); printf ' %s %s;' "$name" "${v:-none}"
        done < "$w/ask"; echo
    done
    echo "== 2b. How clang declares the system's functions for arm64_32 (compare with the compiler's own, compiler/llvm/ir/preamble.blood)"
    # Each by itself too. One that no header declares is said so: the compiler's own declaration then rests on nothing of Apple's.
    cat > "$w/calls" <<'C'
mmap p = mmap(p, n, PROT_READ, MAP_PRIVATE | MAP_ANON, -1, 0)
munmap munmap(p, n)
mprotect mprotect(p, n, PROT_NONE)
madvise madvise(p, n, MADV_FREE)
getentropy getentropy(p, n)
clock_gettime clock_gettime(CLOCK_MONOTONIC, p)
nanosleep nanosleep(p, p)
usleep usleep(1)
kevent64 kevent64(3, p, 1, p, 1, 0, p)
getrlimit getrlimit(RLIMIT_STACK, p)
clock_gettime_nsec_np v = clock_gettime_nsec_np(CLOCK_MONOTONIC)
write write(2, p, n)
pthread_key_create pthread_key_create(p, 0)
pthread_setspecific pthread_setspecific((pthread_key_t)v, p)
pthread_self p = pthread_self()
pthread_create pthread_create(p, 0, p, p)
pthread_attr_init pthread_attr_init(p)
pthread_attr_setstacksize pthread_attr_setstacksize(p, n)
pthread_attr_setguardsize pthread_attr_setguardsize(p, n)
os_sync_wait_on_address os_sync_wait_on_address(p, v, 4, OS_SYNC_WAIT_ON_ADDRESS_NONE)
os_sync_wait_on_address_with_timeout os_sync_wait_on_address_with_timeout(p, v, 4, OS_SYNC_WAIT_ON_ADDRESS_NONE, OS_CLOCK_MACH_ABSOLUTE_TIME, v)
os_sync_wake_by_address_any os_sync_wake_by_address_any(p, 4, OS_SYNC_WAKE_BY_ADDRESS_NONE)
os_sync_wake_by_address_all os_sync_wake_by_address_all(p, 4, OS_SYNC_WAKE_BY_ADDRESS_NONE)
sysctl sysctl(p, 2, p, p, 0, 0)
sysctlbyname sysctlbyname("hw.ncpu", p, p, 0, 0)
sysconf v = (uint64_t)sysconf(_SC_PAGESIZE)
dlopen p = dlopen("x", RTLD_NOW)
dlsym p = dlsym(RTLD_DEFAULT, "x")
dlerror p = dlerror()
_setjmp if (_setjmp(*(jmp_buf *)p)) v = 1
_longjmp _longjmp(*(jmp_buf *)p, 1)
C
    while read -r name what; do
        printf '#include "head.h"\nvoid *calls(void *p, size_t n, uint64_t v) { %s; return (char *)p + v; }\n' "$what" > "$w/one.c"
        if xcrun --sdk watchos clang -target $T -w -O1 -S -emit-llvm "$w/one.c" -o "$w/one.ll" 2> "$w/one.txt" < /dev/null
        then echo "= $(grep -E "^declare .*@\"?(.01)?$name(\\\\01.*)?\"?\(" "$w/one.ll" | sed 's/ local_unnamed_addr.*//; s/ noundef//g' | head -1)"; [ "$name" != dlsym ] || echo "=   RTLD_DEFAULT: $(grep 'call.*dlsym' "$w/one.ll" | grep -o '(i32 [-0-9]* to ptr)')"
        else echo "= $name: NOT DECLARED for watchOS: $(grep -m1 error "$w/one.txt" | sed 's/.*error: //')"; fi
    done < "$w/calls"
    # No header has to declare it for a program to link with it: the core takes its random bytes from getentropy.
    printf '#include <stddef.h>\nint getentropy(void *, size_t);\nint main(void) { char b[8]; return getentropy(b, 8); }\n' > "$w/one.c"
    if xcrun --sdk watchos clang -target $T "$w/one.c" -o "$w/one" 2> "$w/one.txt"; then echo "= getentropy: the SDK's library has it"; else echo "= getentropy: DOES NOT LINK: $(head -3 "$w/one.txt" | tr '\n' ' ')"; fi
    echo "== 3. The machine clang takes for it by itself"
    echo "= $(echo 'int f(void) { return 0; }' | xcrun --sdk watchos clang -target $T -x c -S -emit-llvm -o - - | grep -E 'target datalayout|"target-cpu"' | sed -E 's/.*"target-cpu"="([^"]*)".*"target-features"="([^"]*)".*/cpu \1, \2/' | tr '\n' ' ')" ;;
core)
    echo "== 4. The library of the watch's calls alone"
    echo "= $(command -v blood), $(blood --version), $(shasum -a 256 "$(command -v blood)" | cut -c1-16)"
    rm -rf "${w:?}/only"; python3 "$root/checks/watch/only.py" "$w/only" || exit 1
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
