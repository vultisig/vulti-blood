// crashtest KIND MODES MARKERFILE
//   A plain process that holds a marked (fake) secret and crashes on purpose. arm64 only (macOS and the iOS simulator).
//   KIND   segv | bus | ill | trap | fpe | fpe2 | abrt | stack | exc | none
//   MODES  a comma list of: plain, handlers, altstack, exchandler, nocore, nostderr
// At the crash the 32 marker bytes are: in a stack array, in a heap block, as four 8-byte words in x19..x22,
// and pointed to by x23 (heap) and x24 (stack).
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <unistd.h>

static void only_exit(int n) { _exit(n); }                       // decision 63: nothing else
static void exc_exit(NSException *e) { (void)e; _exit(70); }

static void handlers(int alt) {
    if (alt) {
        stack_t s = { .ss_sp = malloc(65536), .ss_size = 65536, .ss_flags = 0 };
        sigaltstack(&s, NULL);
    }
    struct sigaction a; memset(&a, 0, sizeof a); a.sa_handler = only_exit; sigemptyset(&a.sa_mask); a.sa_flags = alt ? SA_ONSTACK : 0;
    int all[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT };
    for (unsigned i = 0; i < sizeof all / sizeof *all; i++) sigaction(all[i], &a, NULL);
}

#define LOAD "mov x19, %[a]\n mov x20, %[b]\n mov x21, %[c]\n mov x22, %[d]\n mov x23, %[h]\n mov x24, %[s]\n mov x9, %[p]\n"
#define ARGS : : [a] "r"(w[0]), [b] "r"(w[1]), [c] "r"(w[2]), [d] "r"(w[3]), [h] "r"(heap), [s] "r"(stack), [p] "r"(page) \
    : "x0", "x1", "x9", "x19", "x20", "x21", "x22", "x23", "x24", "lr", "memory", "cc"

__attribute__((noinline)) static uint64_t deep(volatile char *p, uint64_t n) {
    volatile char more[4096]; more[0] = p[0]; more[4095] = (char)n;
    return deep(more, n + 1) + (uint64_t)more[4095];
}

__attribute__((noinline)) static void do_crash(const char *kind, const uint64_t *w, char *heap, volatile char *stack, void *page) {
    if (!strcmp(kind, "segv")) __asm__ volatile(LOAD "mov x1, #16\n ldr x0, [x1]\n" ARGS);        // an address no one mapped
    if (!strcmp(kind, "bus")) __asm__ volatile(LOAD "str xzr, [x9]\n" ARGS);                       // a page that is read-only
    if (!strcmp(kind, "ill")) __asm__ volatile(LOAD ".long 0\n" ARGS);                             // udf #0
    if (!strcmp(kind, "trap")) __asm__ volatile(LOAD "brk #1\n" ARGS);                             // what __builtin_trap and Swift make
    if (!strcmp(kind, "fpe")) __asm__ volatile(LOAD "mov w0, #8\n bl _raise\n" ARGS);              // arm64 does not trap an integer division
    if (!strcmp(kind, "fpe2")) __asm__ volatile(LOAD "mrs x0, fpcr\n orr x0, x0, #0x200\n msr fpcr, x0\n fmov d0, #1.0\n movi d1, #0\n fdiv d2, d0, d1\n" ARGS);
    if (!strcmp(kind, "abrt")) __asm__ volatile(LOAD "bl _abort\n" ARGS);
    if (!strcmp(kind, "stack")) { volatile char c = stack[0]; printf("%llu\n", (unsigned long long)deep(&c, 0)); }
    if (!strcmp(kind, "exc")) {                                                                    // the reason carries the marker: what not to do
        @throw [NSException exceptionWithName:@"VBTest" reason:[NSString stringWithFormat:@"reason %s", heap] userInfo:nil];
    }
}

int main(int argc, char **argv) {
    if (argc < 4) return 2;
    const char *kind = argv[1], *modes = argv[2];
    if (strstr(modes, "nocore")) { struct rlimit r = { 0, 0 }; if (setrlimit(RLIMIT_CORE, &r)) return 3; }
    if (strstr(modes, "nostderr")) { int f = open("/dev/null", O_WRONLY); if (f < 0 || dup2(f, 2) < 0) return 4; }
    if (strstr(modes, "handlers")) handlers(0);
    if (strstr(modes, "altstack")) handlers(1);
    if (strstr(modes, "exchandler")) NSSetUncaughtExceptionHandler(exc_exit);
    volatile char stack[33]; char *heap = calloc(1, 33); uint64_t w[4];
    int f = open(argv[3], O_RDONLY); if (f < 0 || read(f, heap, 32) != 32) return 5; close(f);
    for (int i = 0; i < 33; i++) stack[i] = heap[i];
    memcpy(w, heap, 32);
    void *page = mmap(NULL, 16384, PROT_READ, MAP_ANON | MAP_PRIVATE, -1, 0);
    do_crash(kind, w, heap, stack, page);
    return stack[32];          // 0: it did not crash
}
