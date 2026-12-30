// Preloaded into phone.sh's test: every block that the Blood library frees, or leaves behind by growing it, is searched for
// the secrets the test names (wrist_look_for). Blocks that Swift and the Rust free are not looked at: they are not the engine's.
// Blood's runtime keeps small blocks for itself, unless it finds __asan_init: hence that name here. (BLOOD_RT_NOCACHE did not do it in a loaded library.)
// A block is filled when the library takes it, or it would show what they left in it.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <execinfo.h>
#include <malloc.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define MOST 4096
static struct { unsigned char b[96]; size_t n; char what[24]; } words[MOST];
static volatile int count; static long found, looked; static char *lo, *hi;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER; static __thread int inside;
static void (*real_free)(void *); static void *(*real_realloc)(void *, size_t), *(*real_malloc)(size_t);
void wrist_look_for(const unsigned char *p, size_t n, const char *what) {
    if (n < 12) return;
    if (n > 96) n = 96;
    pthread_mutex_lock(&lock);
    if (count < MOST) { memcpy(words[count].b, p, n); words[count].n = n; strncpy(words[count].what, what, 23); __sync_synchronize(); count++; }
    pthread_mutex_unlock(&lock);
}
long wrist_found(long *all) { *all = looked; return found; }
void __asan_init(void) {}
static void range(void) {
    FILE *f = fopen("/proc/self/maps", "r"); char l[512]; if (!f) return;
    while (fgets(l, sizeof l, f)) if (strstr(l, "libvulti_blood.so")) { unsigned long a, b; sscanf(l, "%lx-%lx", &a, &b); if (!lo) lo = (char *)a; hi = (char *)b; }
    fclose(f);
}
static void look(void *p, void *from) {
    if (!p || inside || !count) return;
    inside = 1; if (!lo) range();
    if ((char *)from >= lo && (char *)from < hi) {
        size_t n = malloc_usable_size(p); __sync_fetch_and_add(&looked, 1);
        for (int i = 0; i < count; i++) if (memmem(p, n, words[i].b, words[i].n)) {
            void *at[12]; int k = backtrace(at, 12);
            if (__sync_add_and_fetch(&found, 1) <= 12) { fprintf(stderr, "FREED UNWIPED: %s in %zu bytes\n", words[i].what, n); char **s = backtrace_symbols(at, k); for (int j = 2; s && j < k; j++) fprintf(stderr, "    %s\n", strrchr(s[j], '/') ? strrchr(s[j], '/') : s[j]); }
            break;
        }
    }
    inside = 0;
}
void *malloc(size_t n) {
    if (!real_malloc) real_malloc = dlsym(RTLD_NEXT, "malloc");
    char *from = __builtin_return_address(0); void *p = real_malloc(n);
    if (p && lo && from >= lo && from < hi) memset(p, 0xA7, malloc_usable_size(p));
    return p;
}
void free(void *p) { if (!real_free) real_free = dlsym(RTLD_NEXT, "free"); look(p, __builtin_return_address(0)); real_free(p); }
void *realloc(void *p, size_t n) {
    if (!real_realloc) real_realloc = dlsym(RTLD_NEXT, "realloc");
    void *from = __builtin_return_address(0);
    if (!p || !count || inside || !lo || (char *)from < lo || (char *)from >= hi) return real_realloc(p, n);
    // A block that moves leaves its bytes: moved here by hand, so that they are seen.
    size_t old = malloc_usable_size(p); if (n <= old) return real_realloc(p, n);
    if (!real_malloc) real_malloc = dlsym(RTLD_NEXT, "malloc");
    void *q = real_malloc(n); if (!q) return 0; memset(q, 0xA7, malloc_usable_size(q));
    memcpy(q, p, old); look(p, from); real_free(p); return q;
}

// The stack below a call of the library: cleared before it, searched after it, as deep as DEEP.
enum { DEEP = 160 << 10 };
static long on_stack, scans, used;
__attribute__((noinline)) void wrist_clear(void) { volatile unsigned char *b = __builtin_alloca(DEEP); for (size_t i = 0; i < DEEP; i++) b[i] = 0xA7; }
__attribute__((noinline)) void wrist_stack(long op) {
    if (inside || !count) return;
    inside = 1;
    // Below this frame: nothing of its own is written there before memmem has looked at a copy.
    static __thread unsigned char copy[DEEP]; volatile unsigned char *top = __builtin_frame_address(0);
    for (size_t i = 0; i < DEEP; i++) copy[i] = top[(long)i - DEEP];
    size_t deep = 0; while (deep < DEEP && copy[deep] == 0xA7) deep++;
    __sync_fetch_and_add(&scans, 1); __sync_fetch_and_add(&used, DEEP - deep);
    for (int i = 0; i < count; i++) { unsigned char *at = memmem(copy, DEEP, words[i].b, words[i].n);
        if (at && __sync_add_and_fetch(&on_stack, 1) <= 40) fprintf(stderr, "ON THE STACK: %s, %ld below, after call %ld\n", words[i].what, (long)(copy + DEEP - at), op); }
    inside = 0;
}
/// How often it looked, and how deep the calls went by their mean: 0 would mean that it saw nothing.
long wrist_on_stack(long *times, long *deep) { *times = scans; *deep = scans ? used / scans : 0; return on_stack; }
