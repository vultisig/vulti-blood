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

// Each call of the engine runs on a stack of its own, as checks/wear/apart.py has it: what looks at it afterwards writes nothing over it.
// The registers are put down as the call left them, the vector ones whole, and empty before it. x86-64 with AVX2 alone; elsewhere nothing is searched, and that is said.
enum { DEEP = 512 << 10 };
static long on_stack, in_registers, scans, used;
static unsigned char deep[DEEP] __attribute__((aligned(4096)));
static struct { unsigned char vector[16][32]; unsigned long plain[8]; } regs;
static pthread_mutex_t one = PTHREAD_MUTEX_INITIALIZER;
int wrist_call(void *f, const unsigned long *a, void *top, void *regs);
__asm__(".text\n.globl wrist_call\n.type wrist_call,@function\nwrist_call:\n push %rbp\n push %rbx\n push %r12\n mov %rsp, %rbx\n mov %rcx, %r12\n mov %rdi, %rax\n mov %rsi, %r11\n"
    " mov %rdx, %rsp\n sub $8, %rsp\n pushq 48(%r11)\n mov (%r11), %rdi\n mov 8(%r11), %rsi\n mov 16(%r11), %rdx\n mov 24(%r11), %rcx\n mov 32(%r11), %r8\n mov 40(%r11), %r9\n vzeroall\n call *%rax\n"
    ".irp n,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15\n vmovdqu %ymm\\n, 32*\\n(%r12)\n.endr\n"
    " mov %rcx, 512(%r12)\n mov %rdx, 520(%r12)\n mov %rsi, 528(%r12)\n mov %rdi, 536(%r12)\n mov %r8, 544(%r12)\n mov %r9, 552(%r12)\n mov %r10, 560(%r12)\n mov %r11, 568(%r12)\n"
    " mov %rbx, %rsp\n pop %r12\n pop %rbx\n pop %rbp\n vzeroupper\n ret\n.size wrist_call,.-wrist_call\n");
static void after(long op) {
    inside = 1;
    size_t from = 0; while (from < DEEP && deep[from] == 0xA7) from++;
    if (from < 4096) { fprintf(stderr, "the stack was too small\n"); abort(); }
    scans++; used += DEEP - from;
    for (int i = 0; i < count; i++) {
        unsigned char *at = memmem(deep + from, DEEP - from, words[i].b, words[i].n);
        if (at && ++on_stack <= 60) fprintf(stderr, "ON THE STACK: %s, %ld below, after call %ld\n", words[i].what, (long)(deep + DEEP - at), op);
        // In a register there is room for a piece alone: 8 bytes of it.
        for (size_t k = 0; k + 8 <= words[i].n && k < 32; k += 8) { unsigned char *r = memmem(&regs, sizeof regs, words[i].b + k, 8); if (!r) continue;
            long at_ = r - (unsigned char *)&regs;
            if (++in_registers <= 60) fprintf(stderr, "IN A REGISTER: %s, %s %ld, after call %ld\n", words[i].what, at_ < 512 ? "ymm" : "plain", at_ < 512 ? at_ / 32 : (at_ - 512) / 8, op);
            break; }
    }
    memset(deep + from, 0xA7, DEEP - from);
    inside = 0;
}
/// vb_mac_test_wrist, in its place.
int wrist_apart(unsigned long h, unsigned long op, const unsigned char *a, unsigned long n, unsigned long now, unsigned char *out, unsigned long room) {
    static int (*real)(unsigned long, unsigned long, const unsigned char *, unsigned long, unsigned long, unsigned char *, unsigned long);
    if (!real) real = (void *)dlsym(RTLD_DEFAULT, "vb_mac_test_wrist");
    pthread_mutex_lock(&one);
    if (!scans) { memset(deep, 0xA7, DEEP); }
    unsigned long args[7] = { h, op, (unsigned long)a, n, now, (unsigned long)out, room };
    int got = wrist_call((void *)real, args, deep + DEEP, &regs);
    after((long)op);
    pthread_mutex_unlock(&one);
    return got;
}
/// How often it looked, and how deep the calls went by their mean: 0 would mean that it saw nothing.
long wrist_on_stack(long *times, long *mean, long *registers) { *times = scans; *mean = scans ? used / scans : 0; *registers = in_registers; return on_stack; }
