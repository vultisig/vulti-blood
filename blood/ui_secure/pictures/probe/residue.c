// What a picture codec leaves in the blocks it frees: linked into the probe, its `free` stands before glibc's. Between two calls of `residue_mark` every block that is freed or
// moved is looked at in that moment, and its bytes that are not zero are counted, whatever they are: a filtered, packed or resampled picture is as good as
// the picture, and no search for its bytes would find it. `residue_mark(1)` begins; `residue_mark(0)` ends and gives the count. One thread. Linux, glibc.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <malloc.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <ucontext.h>
#include <unistd.h>

static void (*real_free)(void *);
static void *(*real_realloc)(void *, size_t);
static uint64_t count, blocks, looked;
static int on;

__attribute__((constructor)) static void start(void) {
    real_free = (void (*)(void *))dlsym(RTLD_NEXT, "free");
    real_realloc = (void *(*)(void *, size_t))dlsym(RTLD_NEXT, "realloc");
}
static void look(const void *p) {
    if (!on || !p) return;
    size_t n = malloc_usable_size((void *)p); uint64_t left = 0;
    // Tables of codes and small bookkeeping lie in blocks of any size: all are looked at.
    for (size_t i = 0; i < n; i++) left += ((const uint8_t *)p)[i] != 0;
    looked++; if (left) { blocks++; count += left; }
}
// Zero when it is handed out, or what lay there before the codec ran would be counted as its own.
void *malloc(size_t n) { return calloc(1, n); }
void free(void *p) { if (!real_free) start(); look(p); real_free(p); }
void *realloc(void *p, size_t n) {
    if (!real_realloc) start();
    if (!on) return real_realloc(p, n);
    // As if it always moved: glibc may, and then what was there stays.
    look(p); return real_realloc(p, n);
}
// One call on a stack of its own, all zero before, looked at from outside: a look from the same stack writes over what lies just below its caller. What a call
// leaves is addresses, lengths and the like as well. So the same call is made with two pictures of one size, each in a child that begins as the other did, with
// everything at the same addresses; what is counted is where the two stacks differ.
extern uint64_t probe_held(uint32_t kind, uint32_t w, uint32_t h, uint32_t plain);
extern void probe_job(uint64_t held, uint32_t which);
extern uint32_t probe_went(uint64_t held);
enum { ROOM = 4 << 20, GUARD = 1 << 16 };
static uint8_t *apart[2];
static ucontext_t back, there;
static uint64_t job_held; static uint32_t job_which;
static void job(void) { probe_job(job_held, job_which); }
// 1: it went well; 0: the codec refused; 2: the child ended otherwise.
uint64_t residue_apart(uint32_t kind, uint32_t w, uint32_t h, uint32_t which, uint32_t side, uint32_t plain) {
    side &= 1;
    if (apart[side]) munmap(apart[side], ROOM);
    uint8_t *at = apart[side] = mmap(NULL, ROOM, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    if (at == MAP_FAILED) abort();
    pid_t child = fork();
    if (!child) {
        uint8_t *stack = mremap(at, ROOM, ROOM, MREMAP_MAYMOVE | MREMAP_FIXED, (void *)0x510000000000);
        if (stack == MAP_FAILED || mprotect(stack, GUARD, PROT_NONE)) _exit(2);
        job_held = probe_held(kind, w, h, plain); job_which = which;
        if (!job_held || getcontext(&there)) _exit(2);
        there.uc_stack.ss_sp = stack; there.uc_stack.ss_size = ROOM; there.uc_link = &back;
        makecontext(&there, job, 0);
        if (swapcontext(&back, &there)) _exit(2);
        _exit((int)probe_went(job_held));
    }
    int how = 0;
    return child > 0 && waitpid(child, &how, 0) == child && WIFEXITED(how) ? (uint64_t)WEXITSTATUS(how) : 2;
}
// Bytes in which the two stacks differ; where the topmost and the deepest of them lie below the top; and how deep the calls went.
static uint64_t top_at, deep_at, used;
uint64_t residue_differ(uint32_t what) {
    if (what) return what == 1 ? top_at : what == 2 ? deep_at : used;
    uint64_t n = 0; top_at = deep_at = used = 0;
    for (size_t i = ROOM; i-- > GUARD;) {
        uint8_t a = apart[0][i], b = apart[1][i];
        if (a | b) used = ROOM - i;
        if (a != b) { if (!n) top_at = ROOM - i; deep_at = ROOM - i; n++; }
    }
    if (getenv("RESIDUE_SHOW")) for (size_t i = GUARD & ~7ul; i < ROOM; i += 8) if (memcmp(apart[0] + i, apart[1] + i, 8)) fprintf(stderr, "  -%zu: %016lx %016lx\n", (size_t)ROOM - i, *(uint64_t *)(apart[0] + i), *(uint64_t *)(apart[1] + i));
    return n;
}
// 1: begins. 0: the bytes. 2: the blocks they lie in. 3: the blocks that were looked at.
uint64_t residue_mark(uint32_t what) {
    if (what == 1) { count = blocks = looked = 0; on = 1; return 0; }
    on = 0;
    return what == 0 ? count : what == 2 ? blocks : looked;
}
