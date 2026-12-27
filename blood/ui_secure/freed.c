// Looks into every block at the moment it is freed, before anything can use it again: LD_PRELOAD=freed.so program.
// FREED_WORD is what to look for, in hex and each byte XORed with 0x5A, so that a search of this program's memory does not find it
// here; six of its characters in a row count (FREED_PIECE: how many), in UTF-8 and in UTF-16. Each place that frees some is told once, to FREED_TO.
// FREED_ONLY: a part of the program's path, so that `blood test` is watched where it runs the tests and not where it compiles.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <link.h>
#include <malloc.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum { DEEP = 96, SITES = 4096, MASK = 0x5A };
static void (*real_free)(void *);
static void *(*real_malloc)(size_t);
static uint8_t word[256];
static size_t word_len, PIECE = 6;
static bool begins[256];
static uint64_t sites[SITES];
static size_t site_count;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static __thread int inside;
static char exe[1024], to[1024];
static uintptr_t base, text_from, text_to;

static void start(void) {
    if (real_free) return;
    real_malloc = (void *(*)(size_t))dlsym(RTLD_NEXT, "malloc");
    real_free = (void (*)(void *))dlsym(RTLD_NEXT, "free");
}
// The program itself is the first one told of.
static int own_text(struct dl_phdr_info *i, size_t n, void *none) {
    (void)n; (void)none;
    base = i->dlpi_addr;
    for (int k = 0; k < i->dlpi_phnum; k++) if (i->dlpi_phdr[k].p_type == PT_LOAD && (i->dlpi_phdr[k].p_flags & PF_X)) { text_from = base + i->dlpi_phdr[k].p_vaddr; text_to = text_from + i->dlpi_phdr[k].p_memsz; }
    return 1;
}
static int nibble(char c) { return c >= 'a' ? c - 'a' + 10 : c - '0'; }
__attribute__((constructor)) static void begin(void) {
    start();
    const char *w = getenv("FREED_WORD"), *only = getenv("FREED_ONLY"), *file = getenv("FREED_TO");
    ssize_t n = readlink("/proc/self/exe", exe, sizeof exe - 1u);
    if (!w || !file || (only && (n <= 0 || !strstr(exe, only)))) return;
    snprintf(to, sizeof to, "%s", file);
    // Blood keeps small blocks for itself otherwise, and never frees them.
    setenv("BLOOD_RT_NOCACHE", "1", 1);
    dl_iterate_phdr(own_text, NULL);
    if (getenv("FREED_PIECE")) PIECE = strtoul(getenv("FREED_PIECE"), NULL, 10);
    size_t len = strlen(w) / 2u;
    for (size_t i = 0; i < len && i < sizeof word; i++) word[i] = (uint8_t)(nibble(w[2 * i]) << 4 | nibble(w[2 * i + 1]));
    for (size_t k = 0; k + PIECE <= len; k++) begins[word[k] ^ MASK] = true;
    word_len = len;
    // That somebody looked: nothing found means nothing otherwise.
    char seen[1100];
    snprintf(seen, sizeof seen, "%s.watched", to);
    int f = open(seen, O_WRONLY | O_CREAT | O_APPEND, 0600);
    if (f >= 0) { ssize_t did = write(f, "x", 1u); (void)did; close(f); }
}
// 8 or 16 for how the characters are written, 0: none is there.
static int holds(const uint8_t *b, size_t n) {
    for (size_t i = 0; i + PIECE <= n; i++) {
        if (!begins[b[i]]) continue;
        for (size_t k = 0; k + PIECE <= word_len; k++) {
            size_t j = 0;
            while (j < PIECE && (b[i + j] ^ MASK) == word[k + j]) j++;
            if (j == PIECE) return 8;
            if (i + 2 * PIECE > n) continue;
            for (j = 0; j < PIECE && (b[i + 2 * j] ^ MASK) == word[k + j] && b[i + 2 * j + 1] == 0; ) j++;
            if (j == PIECE) return 16;
        }
    }
    return 0;
}
// `blood test` removes the program when it is done, and freed.py wants its names.
// It may make several of them, and an address says nothing without the one that it is in: `program` tells them apart by a part of their code.
static uint64_t program;
static void keep_program(void) {
    char name[1100], part[65536];
    program = 14695981039346656037uLL;
    for (uintptr_t p = text_from; p + 8u <= text_to; p += 512u) { uint64_t w; memcpy(&w, (void *)p, 8u); program = (program ^ w) * 1099511628211uLL; }
    snprintf(name, sizeof name, "%s.program.%llx", to, (unsigned long long)program);
    int in = open("/proc/self/exe", O_RDONLY), out = open(name, O_WRONLY | O_CREAT | O_EXCL, 0700);
    for (ssize_t n; in >= 0 && out >= 0 && (n = read(in, part, sizeof part)) > 0; ) { ssize_t did = write(out, part, (size_t)n); (void)did; }
    if (in >= 0) close(in);
    if (out >= 0) close(out);
}
// Where this thread's stack ends.
static __thread uintptr_t *stack_top;
static uintptr_t *stack_end(void) {
    pthread_attr_t a;
    void *low;
    size_t size;
    if (!stack_top && pthread_getattr_np(pthread_self(), &a) == 0) {
        if (pthread_attr_getstack(&a, &low, &size) == 0) stack_top = (uintptr_t *)((char *)low + size);
        pthread_attr_destroy(&a);
    }
    return stack_top ? stack_top : (uintptr_t *)__builtin_frame_address(0);
}
static void look(uint8_t *p, void *caller) {
    if (!p || inside || !word_len) return;
    size_t n = malloc_usable_size(p);
    int kind = holds(p, n);
    if (!kind) return;
    inside = 1;
    // Blood's functions keep the frame pointer: each frame holds the one before it and where it returns to. A function without a frame (the runtime's own
    // C, a leaf) is skipped, but for the one that called free.
    void *at[DEEP];
    int d = 0;
    if ((uintptr_t)caller >= text_from && (uintptr_t)caller < text_to) at[d++] = caller;
    for (uintptr_t *f = __builtin_frame_address(0), *top = stack_end(); f < top - 1 && d < DEEP; ) {
        if (f[1] >= text_from && f[1] < text_to && (!d || at[d - 1] != (void *)f[1])) at[d++] = (void *)f[1];
        uintptr_t *up = (uintptr_t *)f[0];
        if (up <= f || ((uintptr_t)up & 7u)) break;
        f = up;
    }
    uint64_t key = 14695981039346656037uLL;
    for (int i = 0; i < d; i++) key = (key ^ (uint64_t)(uintptr_t)at[i]) * 1099511628211uLL;
    pthread_mutex_lock(&mu);
    size_t s = 0;
    while (s < site_count && sites[s] != key) s++;
    if (s == site_count && s < SITES) {
        if (!site_count) keep_program();
        sites[site_count++] = key;
        char line[4096];
        size_t len = (size_t)snprintf(line, sizeof line, "freed UTF-%d %zu bytes %llx", kind, n, (unsigned long long)program);
        for (int k = 0; k < d; k++) len += (size_t)snprintf(line + len, sizeof line - len, " %zx", (size_t)((uintptr_t)at[k] - base));
        line[len++] = '\n';
        int f = open(to, O_WRONLY | O_CREAT | O_APPEND, 0600);
        if (f >= 0) { ssize_t did = write(f, line, len); (void)did; close(f); }
    }
    pthread_mutex_unlock(&mu);
    // Told once: the next one that gets this block shall not be told for it.
    memset(p, 0, n);
    __asm__ volatile("" : : "r"(p) : "memory");
    inside = 0;
}
void free(void *p) { start(); look(p, __builtin_return_address(0)); real_free(p); }
// The old block of a realloc that moves goes back as it is. Here it always moves, so that it is looked at.
void *realloc(void *p, size_t n) {
    start();
    if (!p) return real_malloc(n);
    if (!n) { look(p, __builtin_return_address(0)); real_free(p); return NULL; }
    void *q = real_malloc(n);
    if (!q) return NULL;
    size_t old = malloc_usable_size(p);
    memcpy(q, p, old < n ? old : n);
    look(p, __builtin_return_address(0));
    real_free(p);
    return q;
}
