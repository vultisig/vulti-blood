// What a picture codec leaves in the blocks it frees: linked into the probe, its `free` stands before glibc's. Between two calls of `residue_mark` every block that is freed or
// moved is looked at in that moment, and its bytes that are not zero are counted, whatever they are: a filtered, packed or resampled picture is as good as
// the picture, and no search for its bytes would find it. `residue_mark(1)` begins; `residue_mark(0)` ends and gives the count. One thread. Linux, glibc.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <malloc.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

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
// What is not zero in the 96 KiB of the stack below the caller, past what this look itself uses.
__attribute__((noinline)) uint64_t residue_stack(void) {
    volatile const uint8_t *here = __builtin_frame_address(0); uint64_t left = 0;
    for (size_t i = 1024; i < 98304; i++) left += here[-(ptrdiff_t)i] != 0;
    return left;
}
// 1: begins. 0: the bytes. 2: the blocks they lie in. 3: the blocks that were looked at.
uint64_t residue_mark(uint32_t what) {
    if (what == 1) { count = blocks = looked = 0; on = 1; return 0; }
    on = 0;
    return what == 0 ? count : what == 2 ? blocks : looked;
}
