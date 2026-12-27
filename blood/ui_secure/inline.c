// Sees a short text lie in a value itself (Blood keeps up to 23 bytes there) while it is on the stack: LD_PRELOAD=inline.so program.
// Each move of such a value leaves the bytes behind, where no wipe finds them, and what is built there next may carry them into a block: an enum's or an
// Option's unused room is copied as it is. At each call of malloc and free it looks at the 48 KB of the stack above, and tells each place once, with the
// calls that are open. INLINE_WORD: in hex, each byte XORed with 0x5A. INLINE_TO: the file.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <link.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum { DEEP = 40, SITES = 4096, FAR = 48 * 1024 };
static void *(*real_malloc)(size_t);
static void (*real_free)(void *);
static uintptr_t base, text_from, text_to;
static uint64_t word[3], sites[SITES];
static int site_count;
static bool on;
static char to[1024];
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static __thread bool inside;
static __thread uintptr_t stack_top;

static void start(void) {
    if (real_free) return;
    real_malloc = (void *(*)(size_t))dlsym(RTLD_NEXT, "malloc");
    real_free = (void (*)(void *))dlsym(RTLD_NEXT, "free");
}
static int own_text(struct dl_phdr_info *i, size_t n, void *none) {
    (void)n; (void)none;
    base = i->dlpi_addr;
    for (int k = 0; k < i->dlpi_phnum; k++) if (i->dlpi_phdr[k].p_type == PT_LOAD && (i->dlpi_phdr[k].p_flags & PF_X)) { text_from = base + i->dlpi_phdr[k].p_vaddr; text_to = text_from + i->dlpi_phdr[k].p_memsz; }
    return 1;
}
__attribute__((constructor)) static void begin(void) {
    start();
    const char *w = getenv("INLINE_WORD"), *file = getenv("INLINE_TO");
    if (!w || !file || strlen(w) > 46u) return;
    snprintf(to, sizeof to, "%s", file);
    // Blood keeps small blocks for itself otherwise, and calls neither.
    setenv("BLOOD_RT_NOCACHE", "1", 1);
    dl_iterate_phdr(own_text, NULL);
    // Kept as it was given, or this would find its own.
    uint8_t b[24];
    memset(b, 0x5A, sizeof b);
    size_t n = strlen(w) / 2u;
    for (size_t i = 0; i < n; i++) { unsigned v = 0; sscanf(w + 2u * i, "%2x", &v); b[i] = (uint8_t)v; }
    b[23] = (uint8_t)((0x80u | n) ^ 0x5Au);
    memcpy(word, b, sizeof word);
    on = true;
}
static void look(void *caller) {
    if (!on || inside) return;
    inside = true;
    if (!stack_top) {
        pthread_attr_t a;
        void *low;
        size_t size;
        if (pthread_getattr_np(pthread_self(), &a) == 0) { if (pthread_attr_getstack(&a, &low, &size) == 0) stack_top = (uintptr_t)low + size; pthread_attr_destroy(&a); }
    }
    const uint64_t k = 0x5A5A5A5A5A5A5A5AuLL;
    uintptr_t from = (uintptr_t)__builtin_frame_address(0) & ~(uintptr_t)7u, end = from + FAR;
    if (stack_top < from + 24u) { inside = false; return; }
    if (end > stack_top - 24u) end = stack_top - 24u;
    for (const uint64_t *q = (const uint64_t *)from; (uintptr_t)q < end; q++) {
        if ((q[0] ^ k) != word[0] || (q[1] ^ k) != word[1] || (q[2] ^ k) != word[2]) continue;
        uintptr_t at[DEEP];
        int d = 0;
        if ((uintptr_t)caller >= text_from && (uintptr_t)caller < text_to) at[d++] = (uintptr_t)caller;
        for (const uintptr_t *f = __builtin_frame_address(0); (uintptr_t)f < stack_top - 16u && d < DEEP; ) {
            if (f[1] >= text_from && f[1] < text_to && (!d || at[d - 1] != f[1])) at[d++] = f[1];
            const uintptr_t *up = (const uintptr_t *)f[0];
            if (up <= f || ((uintptr_t)up & 7u)) break;
            f = up;
        }
        uint64_t key = 14695981039346656037uLL;
        for (int i = 0; i < d && i < 6; i++) key = (key ^ at[i]) * 1099511628211uLL;
        pthread_mutex_lock(&mu);
        int s = 0;
        while (s < site_count && sites[s] != key) s++;
        if (s == site_count && s < SITES) {
            sites[site_count++] = key;
            char line[1024];
            size_t len = 0;
            for (int i = 0; i < d; i++) len += (size_t)snprintf(line + len, sizeof line - len, "%zx ", (size_t)(at[i] - base));
            line[len++] = '\n';
            int f = open(to, O_WRONLY | O_CREAT | O_APPEND, 0600);
            if (f >= 0) { ssize_t did = write(f, line, len); (void)did; close(f); }
        }
        pthread_mutex_unlock(&mu);
        break;
    }
    inside = false;
}
void *malloc(size_t n) { start(); look(__builtin_return_address(0)); return real_malloc(n); }
void free(void *p) { start(); look(__builtin_return_address(0)); real_free(p); }
