// Looks into every block at the moment it is freed, before anything can use it again: LD_PRELOAD=freed.so program. From blood/ui_secure/freed.c,
// for many patterns at once. FREED_WORD: a file of lines "name,part hex" (8 to 32 bytes each), as mac/blood-ffi's searches have them; they are
// kept masked, so that a search of this program's memory does not find them here. Each place that frees one is told once, to FREED_TO.
// FREED_ONLY: a part of the program's path, to watch no other.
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
enum { WORDS = 512, LONG = 32 };
static uint8_t words_[WORDS][LONG]; static uint8_t lens[WORDS]; static char names[WORDS][32]; static size_t words;
static bool begins[65536];
static uint64_t sites[SITES];
static size_t site_count;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static __thread int inside;
static char exe[1024], to[1024];
static uintptr_t base, text_from, text_to, *stack_top;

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
    // Blood keeps small blocks for itself otherwise, and never frees them. FREED_CACHE=1: it may, as in the app, where a block is made of another's leavings.
    if (!getenv("FREED_CACHE")) setenv("BLOOD_RT_NOCACHE", "1", 1);
    dl_iterate_phdr(own_text, NULL);
    pthread_attr_t a;
    void *low;
    size_t size;
    if (pthread_getattr_np(pthread_self(), &a) == 0 && pthread_attr_getstack(&a, &low, &size) == 0) stack_top = (uintptr_t *)((char *)low + size);
    // Lines "name,part hex": the patterns of mac/blood-ffi's searches. Masked as they are read; no buffer keeps them.
    FILE *f0 = fopen(w, "r"); char name[32], hex[3] = {0};
    if (!f0) return;
    setvbuf(f0, NULL, _IONBF, 0);
    while (words < WORDS && fscanf(f0, "%31s", name) == 1) {
        size_t k = 0; int c = fgetc(f0);
        for (; (c = fgetc(f0)) != EOF && c != '\n'; ) { int d = fgetc(f0); if (k < LONG) words_[words][k] = (uint8_t)(nibble((char)c) << 4 | nibble((char)d)) ^ MASK; k++; }
        if (!strchr(name, ',') || k < 8 || k > LONG) { memset(words_[words], 0, LONG); continue; }
        lens[words] = (uint8_t)k; strcpy(names[words], name);
        begins[(words_[words][0] ^ MASK) << 8 | (words_[words][1] ^ MASK)] = true; words++;
    }
    fclose(f0); (void)hex;
    // That somebody looked: nothing found means nothing otherwise.
    char seen[1100];
    snprintf(seen, sizeof seen, "%s.watched", to);
    int f = open(seen, O_WRONLY | O_CREAT | O_APPEND, 0600);
    if (f >= 0) { dprintf(f, "%zu patterns\n", words); close(f); }
}
// The first pattern that lies in the block, or -1.
static int holds(const uint8_t *b, size_t n) {
    for (size_t i = 0; i + 8 <= n; i++) {
        if (!begins[b[i] << 8 | b[i + 1]]) continue;
        for (size_t k = 0; k < words; k++) { size_t j = 0; if (i + lens[k] > n) continue; while (j < lens[k] && (b[i + j] ^ MASK) == words_[k][j]) j++; if (j == lens[k]) return (int)k; }
    }
    return -1;
}
// `blood test` removes the program when it is done, and freed.py wants its names.
static void keep_program(void) {
    char name[1100], part[65536];
    snprintf(name, sizeof name, "%s.program", to);
    int in = open("/proc/self/exe", O_RDONLY), out = open(name, O_WRONLY | O_CREAT | O_EXCL, 0700);
    for (ssize_t n; in >= 0 && out >= 0 && (n = read(in, part, sizeof part)) > 0; ) { ssize_t did = write(out, part, (size_t)n); (void)did; }
    if (in >= 0) close(in);
    if (out >= 0) close(out);
}
static void look(uint8_t *p) {
    if (!p || inside || !words) return;
    size_t n = malloc_usable_size(p);
    int kind = holds(p, n);
    if (kind < 0) return;
    inside = 1;
    // Blood's functions have no tables to unwind by: every word on the stack that a call left there.
    void *at[DEEP];
    int d = 0;
    uintptr_t *sp = __builtin_frame_address(0), *top = sp + 4096;
    { pthread_attr_t a; void *low; size_t size; uintptr_t *end = stack_top;
      if (pthread_getattr_np(pthread_self(), &a) == 0) { if (pthread_attr_getstack(&a, &low, &size) == 0) end = (uintptr_t *)((char *)low + size); pthread_attr_destroy(&a); }
      if (top > end) top = end; }
    for (; sp < top && d < DEEP; sp++) if (*sp >= text_from + 5u && *sp < text_to && (((uint8_t *)*sp)[-5] == 0xE8 || ((uint8_t *)*sp)[-2] == 0xFF || ((uint8_t *)*sp)[-3] == 0xFF)) at[d++] = (void *)*sp;
    uint64_t key = 14695981039346656037uLL + (uint64_t)kind;
    for (int i = 0; i < d; i++) key = (key ^ (uint64_t)(uintptr_t)at[i]) * 1099511628211uLL;
    pthread_mutex_lock(&mu);
    size_t s = 0;
    while (s < site_count && sites[s] != key) s++;
    if (s == site_count && s < SITES) {
        sites[site_count++] = key;
        char line[4096];
        size_t len = (size_t)snprintf(line, sizeof line, "freed %s %zu bytes", names[kind], n);
        for (int k = 0; k < d; k++) len += (size_t)snprintf(line + len, sizeof line - len, " %zx", (size_t)((uintptr_t)at[k] - base));
        line[len++] = '\n';
        int f = open(to, O_WRONLY | O_CREAT | O_APPEND, 0600);
        if (site_count == 1u) keep_program();
        if (f >= 0) { ssize_t did = write(f, line, len); (void)did; close(f); }
    }
    pthread_mutex_unlock(&mu);
    // Told once: the next one that gets this block shall not be told for it.
    memset(p, 0, n);
    __asm__ volatile("" : : "r"(p) : "memory");
    inside = 0;
}
void free(void *p) { start(); look(p); real_free(p); }
// The old block of a realloc that moves goes back as it is. Here it always moves, so that it is looked at.
void *realloc(void *p, size_t n) {
    start();
    if (!p) return real_malloc(n);
    if (!n) { free(p); return NULL; }
    void *q = real_malloc(n);
    if (!q) return NULL;
    size_t old = malloc_usable_size(p);
    memcpy(q, p, old < n ? old : n);
    look(p);
    real_free(p);
    return q;
}
