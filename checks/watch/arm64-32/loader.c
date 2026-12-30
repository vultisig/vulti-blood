// Runs the core's arm64_32 machine code without a watch. It is a watchOS program (Mach-O, 32-bit pointers); its instructions are any 64-bit ARM's.
// This program is for Linux on arm64, run by qemu-aarch64: it puts the watch's program below 4 GiB, stands in for the functions of Apple's library
// that it calls, and gives them to mac/blood-ffi/test.c, whose cases vulti-ffi answered. TESTS ONLY.
//
// What this shows: the compiler's code for the target, Blood's runtime and the core with 32-bit pointers and sizes. What it does not: Apple's
// functions themselves (their stand-ins below take what this file believes they take), threads, the linker of Xcode, a watch's processor.
//
// Below 4 GiB, from the bottom: the watch's program (from 0x4000), what it maps itself (0x31000000), this program and its heap (0x60000000).
// A pointer or size from the program comes in the low half of a register and the upper half may hold anything: hence uint32_t everywhere.
#define _GNU_SOURCE
#include <errno.h>
#include <malloc.h>
#include <math.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
typedef uint32_t u32; typedef uint64_t u64;
#define P(a) ((void *)(uintptr_t)(u32)(a))
static u32 low(const void *p) { uintptr_t a = (uintptr_t)p; if (a >> 32) { fprintf(stderr, "loader: an address above 4 GiB\n"); _exit(3); } return (u32)a; }

// ---------------------------------------------------------------- Apple's functions, as the program calls them
int getentropy(void *to, size_t n);                              // test.c's
static u32 my_errno, no_environ[2], environ_at;
static u32 s_errno(void) { return low(&my_errno); }
static u32 s_environ(void) { environ_at = low(no_environ); return low(&environ_at); }
static u32 s_malloc(u32 n) { return low(malloc(n)); }
static u32 s_calloc(u32 n, u32 m) { return low(calloc(n, m)); }
static u32 s_realloc(u32 p, u32 n) { return low(realloc(P(p), n)); }
static void s_free(u32 p) { free(P(p)); }
static int s_posix_memalign(u32 to, u32 align, u32 n) { void *p = memalign(align, n); if (!p) return 12; *(u32 *)P(to) = low(p); return 0; }
static u32 s_memcpy(u32 a, u32 b, u32 n) { memcpy(P(a), P(b), n); return a; }
static u32 s_memmove(u32 a, u32 b, u32 n) { memmove(P(a), P(b), n); return a; }
static u32 s_memset(u32 a, int c, u32 n) { memset(P(a), c, n); return a; }
static void s_bzero(u32 a, u32 n) { memset(P(a), 0, n); }
static void s_pattern(u32 a, u32 from, u32 n) { uint8_t *to = P(a), *p = P(from); for (u32 i = 0; i < n; i++) to[i] = p[i & 15]; }
static int s_memcmp(u32 a, u32 b, u32 n) { return memcmp(P(a), P(b), n); }
static u32 s_memchr(u32 a, int c, u32 n) { return low(memchr(P(a), c, n)); }
static u32 s_strlen(u32 a) { return (u32)strlen(P(a)); }
static int s_getentropy(u32 to, u32 n) { return getentropy(P(to), n); }
static u32 next_map = 0x31000000;
// NO_MAP=k: the k-th call and all after it get MAP_FAILED, as when the system has no room.
static u32 s_mmap(u32 at, u32 n, int prot, int flags, int fd, u64 off) {
    static long calls, none = -1; if (none < 0) none = getenv("NO_MAP") ? atol(getenv("NO_MAP")) : 0;
    if (none && ++calls >= none) { if (calls == none) fprintf(stderr, "loader: mmap call %ld gets MAP_FAILED\n", calls); my_errno = 12; return (u32)-1; }
    (void)off; if (!(flags & 0x1000) || fd != -1) { my_errno = 22; return (u32)-1; }                     // MAP_ANON alone
    n = (n + 0x3fff) & ~0x3fffu; if (!(flags & 0x10)) { at = next_map; next_map += n + 0x4000; if (next_map > 0x5f000000u) { fprintf(stderr, "loader: no room\n"); _exit(3); } }
    void *p = mmap(P(at), n, prot & 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED, -1, 0); return p == MAP_FAILED ? (u32)-1 : low(p);
}
static int s_munmap(u32 p, u32 n) { return munmap(P(p), (n + 0x3fff) & ~0x3fffu); }
static int s_madvise(u32 p, u32 n, int how) { (void)p; (void)n; (void)how; return 0; }
static int s_mprotect(u32 p, u32 n, int prot) { return mprotect(P(p), n, prot & 7); }
static u64 s_nsec(int id) { (void)id; struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (u64)t.tv_sec * 1000000000u + (u64)t.tv_nsec; }
// `time_t` and `long` have 32 bits on arm64_32: so I believe; the Mac says (watch/arm64-32-mac.sh). WIDE_TIME=1: as if time_t had 64.
static int s_clock_gettime(int id, u32 to) {
    struct timespec t; clock_gettime(id ? CLOCK_MONOTONIC : CLOCK_REALTIME, &t);
    if (getenv("WIDE_TIME")) { *(u64 *)P(to) = (u64)t.tv_sec; ((u32 *)P(to))[2] = (u32)t.tv_nsec; ((u32 *)P(to))[3] = 0; } else { ((u32 *)P(to))[0] = (u32)t.tv_sec; ((u32 *)P(to))[1] = (u32)t.tv_nsec; }
    return 0;
}
static int s_zero(void) { return 0; }
static int s_minus(void) { return -1; }
// One thread: nobody waits. A wait is not given: it would never end.
static int s_wake(void) { my_errno = 2; return -1; }
static int s_page(void) { return 16384; }
static u32 s_sysconf(int name) { return name == 29 ? 16384 : name == 58 || name == 57 ? 1 : (u32)-1; }   // _SC_PAGESIZE, the processors
static int s_key_create(u32 key, u32 end) { (void)end; *(u32 *)P(key) = 257; return 0; }
static u32 s_self(void) { static u32 me[64]; return low(me); }
static int s_one(void) { return 1; }
static int s_write(int fd, u32 p, u32 n) { return (int)write(fd, P(p), n); }
// Apple passes what follows the text on the stack: the text alone is told.
static int s_snprintf(u32 to, u32 n, u32 f) { size_t l = strlen(P(f)); if (n) { size_t k = l < n - 1 ? l : n - 1; memcpy(P(to), P(f), k); ((char *)P(to))[k] = 0; } return (int)l; }
static int s_dprintf(int fd, u32 f) { return (int)write(fd, P(f), strlen(P(f))); }
static float s_expf(float x) { return expf(x); } static float s_cosf(float x) { return cosf(x); } static float s_logf(float x) { return logf(x); }
static float s_powf(float x, float y) { return powf(x, y); } static float s_hypotf(float x, float y) { return hypotf(x, y); }
static float s_fmodf(float x, float y) { return fmodf(x, y); }
static void s_exit(int c) { fprintf(stderr, "loader: the program ends itself: %d\n", c); _exit(3); }

// Registers as Apple's: x19 to x30, sp, d8 to d15, which is less than the room it gives.
int s_setjmp(void *); void s_longjmp(void *, int); u32 tlv(u32); u64 tlv_base;
__asm__(".text\n.globl s_setjmp\ns_setjmp:\n mov w0, w0\n stp x19, x20, [x0]\n stp x21, x22, [x0, 16]\n stp x23, x24, [x0, 32]\n stp x25, x26, [x0, 48]\n stp x27, x28, [x0, 64]\n stp x29, x30, [x0, 80]\n mov x2, sp\n str x2, [x0, 96]\n"
    " stp d8, d9, [x0, 104]\n stp d10, d11, [x0, 120]\n stp d12, d13, [x0, 136]\n stp d14, d15, [x0, 152]\n mov w0, 0\n ret\n"
    ".globl s_longjmp\ns_longjmp:\n mov w0, w0\n ldp x19, x20, [x0]\n ldp x21, x22, [x0, 16]\n ldp x23, x24, [x0, 32]\n ldp x25, x26, [x0, 48]\n ldp x27, x28, [x0, 64]\n ldp x29, x30, [x0, 80]\n ldr x2, [x0, 96]\n mov sp, x2\n"
    " ldp d8, d9, [x0, 104]\n ldp d10, d11, [x0, 120]\n ldp d12, d13, [x0, 136]\n ldp d14, d15, [x0, 152]\n cmp w1, 0\n csinc w0, w1, wzr, ne\n ret\n"
    // A thread's own variables: a record of three words, whose third is the place. Every register but x0 stays. One thread, one place.
    ".globl tlv\ntlv:\n mov w0, w0\n ldr w16, [x0, 8]\n adrp x17, tlv_base\n ldr x17, [x17, :lo12:tlv_base]\n add x0, x17, x16\n ret\n");

static const struct { const char *name; void *to; } HAVE[] = {
    {"___error", s_errno}, {"__NSGetEnviron", s_environ}, {"_malloc", s_malloc}, {"_calloc", s_calloc}, {"_realloc", s_realloc}, {"_free", s_free}, {"_posix_memalign", s_posix_memalign},
    {"_memcpy", s_memcpy}, {"_memmove", s_memmove}, {"_memset", s_memset}, {"_bzero", s_bzero}, {"_memset_pattern16", s_pattern}, {"_memcmp", s_memcmp}, {"_memchr", s_memchr}, {"_strlen", s_strlen}, {"_getentropy", s_getentropy},
    {"_mmap", s_mmap}, {"_munmap", s_munmap}, {"_madvise", s_madvise}, {"_mprotect", s_mprotect}, {"_clock_gettime", s_clock_gettime}, {"_clock_gettime_nsec_np", s_nsec},
    {"_dlsym", s_zero}, {"_dlerror", s_zero}, {"_issetugid", s_zero}, {"_getpagesize", s_page}, {"_sysconf", s_sysconf}, {"_getrlimit", s_minus}, {"_sysctl", s_minus}, {"_sysctlbyname", s_minus}, {"_pthread_atfork", s_zero}, {"_atexit", s_zero}, {"__tlv_atexit", s_zero},
    {"_pthread_key_create", s_key_create}, {"_pthread_setspecific", s_zero}, {"_pthread_self", s_self}, {"_pthread_main_np", s_zero}, {"_pthread_is_threaded_np", s_one}, {"_getpid", s_one}, {"_getppid", s_one}, {"_sched_yield", s_zero},
    {"_write", s_write}, {"_snprintf", s_snprintf}, {"_dprintf", s_dprintf}, {"__exit", s_exit}, {"__setjmp", s_setjmp}, {"__longjmp", s_longjmp}, {"__tlv_bootstrap", tlv},
    {"_os_sync_wake_by_address_all", s_wake}, {"_os_sync_wake_by_address_any", s_wake}, {"_mach_thread_self", s_one}, {"_mach_port_deallocate", s_zero}, {"_thread_info", s_one},
    {"_sin", sin}, {"_cos", cos}, {"_exp", exp}, {"_pow", pow}, {"_expf", s_expf}, {"_cosf", s_cosf}, {"_logf", s_logf}, {"_powf", s_powf}, {"_hypotf", s_hypotf}, {"_fmodf", s_fmodf}, {"_fmod", fmod},
};

// ------------------------------------------------------------------------------------------------- putting it there
static const char *missing[512]; static int missed;
static __attribute__((noreturn)) void never(int k) { fprintf(stderr, "loader: the program calls %s, which has no stand-in\n", missing[k]); _exit(3); }
/* A name with no stand-in gets a place of its own that says so when it is called. */
static u32 refuse(const char *name) {
    static u32 *code; if (!code) code = mmap(P(0x30000000), 65536, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED, -1, 0);
    u32 *c = code + 8 * missed; u64 to = (u64)(uintptr_t)never; missing[missed] = strdup(name);
    c[0] = 0x52800000u | (u32)missed << 5; c[1] = 0x58000070u; c[2] = 0xd61f0200u; c[3] = 0xd503201fu; memcpy(c + 4, &to, 8); missed++;   // mov w0, k; ldr x16, +12; br x16
    __builtin___clear_cache((char *)c, (char *)(c + 8)); return low(c);
}
static u32 stand(const char *name) { for (size_t i = 0; i < sizeof HAVE / sizeof *HAVE; i++) if (!strcmp(HAVE[i].name, name)) return low(HAVE[i].to); return refuse(name); }

typedef int32_t (*Call)(u32 op, u32 a, u32 n, u32 x, u32 out, u32 cap); Call w32_call; int32_t (*w32_enter)(void), (*w32_code)(void); void (*w32_leave)(void);
static u32 need(const char *names, const char *want) {
    FILE *f = fopen(names, "r"); char n[256]; u32 at, got = 0; if (!f) { perror(names); exit(2); }
    while (fscanf(f, "%x %255s", &at, n) == 2) if (!strcmp(n, want)) got = at;
    fclose(f); if (!got) { fprintf(stderr, "loader: no %s\n", want); exit(2); } return got;
}
/* W32: a folder with `program`, `binds` (address name addend) and `names` (address name), as run.sh writes them. */
__attribute__((constructor)) static void load(void) {
    const char *dir = getenv("W32"); char path[4096]; if (!dir) { fprintf(stderr, "loader: W32 is not set\n"); exit(2); }
    mallopt(M_ARENA_MAX, 1); mallopt(M_MMAP_MAX, 0);                                                                                  // else a large block lies above 4 GiB
    snprintf(path, sizeof path, "%s/program", dir); FILE *f = fopen(path, "rb"); if (!f) { perror(path); exit(2); }
    fseek(f, 0, SEEK_END); long size = ftell(f); rewind(f); uint8_t *b = malloc(size); if (fread(b, 1, size, f) != (size_t)size) exit(2); fclose(f);
    u32 *h = (u32 *)b; if (h[0] != 0xfeedfaceu || h[1] != 0x0200000cu) { fprintf(stderr, "loader: not an arm64_32 program\n"); exit(2); }
    u32 tls_from = 0, tls_to = 0; uint8_t *c = b + 28;
    for (u32 i = 0; i < h[4]; i++, c += ((u32 *)c)[1]) {
        u32 *l = (u32 *)c; if (l[0] != 1) continue;                                                           // LC_SEGMENT
        u32 at = l[6], room = l[7], from = l[8], n = l[9]; if (!l[10] || !room) continue;                      // __PAGEZERO
        void *p = mmap(P(at), room, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0); if (p != P(at)) { fprintf(stderr, "loader: %x is taken\n", at); exit(2); }
        memcpy(p, b + from, n);
        for (u32 s = 0, *q = l + 14; s < l[12]; s++, q += 17) { u32 kind = q[14] & 0xff; if (kind == 0x11 || kind == 0x12) { if (!tls_from || q[8] < tls_from) tls_from = q[8]; if (q[8] + q[9] > tls_to) tls_to = q[8] + q[9]; } }
        __builtin___clear_cache(p, (char *)p + room);
    }
    free(b); void *own = memalign(4096, tls_to - tls_from + 4096); memset(own, 0, tls_to - tls_from + 4096); memcpy(own, P(tls_from), tls_to - tls_from); tlv_base = low(own);
    snprintf(path, sizeof path, "%s/binds", dir); f = fopen(path, "r"); if (!f) { perror(path); exit(2); }
    u32 at; char name[256]; int add; while (fscanf(f, "%x %255s %d", &at, name, &add) == 3) *(u32 *)P(at) = stand(name) + (u32)add;
    fclose(f);
    snprintf(path, sizeof path, "%s/names", dir);
    w32_call = (Call)(uintptr_t)need(path, "_w32_call"); w32_enter = (void *)(uintptr_t)need(path, "_blood_thread_enter"); w32_leave = (void *)(uintptr_t)need(path, "_blood_thread_leave"); w32_code = (void *)(uintptr_t)need(path, "_blood_last_trap_code");
}
