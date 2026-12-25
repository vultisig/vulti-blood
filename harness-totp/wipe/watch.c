/* Looks at every block the process frees, for a secret left in it. Put under
 * check.c's process with DYLD_INSERT_LIBRARIES (macOS) or LD_PRELOAD (Linux),
 * so that it sees the Blood library's malloc and free. */
#ifdef __APPLE__
#include <malloc/malloc.h>
#define its_malloc malloc
#define its_free free
#else
#include <errno.h>
#include <malloc.h>
#include <stdint.h>
#define malloc_size(p) malloc_usable_size((void *)(p))
/* glibc's own, under the names this library takes from it. */
extern void *__libc_malloc(size_t);
extern void __libc_free(void *);
extern void *__libc_memalign(size_t, size_t);
#define its_malloc __libc_malloc
#define its_free __libc_free
#endif
#include <stdlib.h>
#include <string.h>

unsigned char watch_needles[128][8];
int watch_count;
int watch_on;
int watch_found;

static void look(const void *p) {
    size_t n = p ? malloc_size(p) : 0;
    if (!watch_on) return;
    for (size_t i = 0; i + 8 <= n; i++) {
        unsigned char w[8];
        for (int k = 0; k < 8; k++) {
            unsigned char b = ((const unsigned char *)p)[i + k];
            w[k] = b >= 'a' && b <= 'z' ? b - 32 : b;
        }
        for (int k = 0; k < watch_count; k++)
            if (memcmp(w, watch_needles[k], 8) == 0) {
                watch_found++;
                return;
            }
    }
}

/* Zeroed, so that a block holds nothing its owner did not write. */
static void *my_malloc(size_t n) {
    void *p = its_malloc(n);
    if (p) memset(p, 0, malloc_size(p));
    return p;
}

static void my_free(void *p) {
    look(p);
    its_free(p);
}

static void *my_realloc(void *p, size_t n) {
    void *q = my_malloc(n);
    if (!q) return 0;
    if (p) {
        size_t had = malloc_size(p);
        memcpy(q, p, had < n ? had : n);
        my_free(p);
    }
    return q;
}

#ifdef __APPLE__
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *mine, *its; } swaps[] = {
    {(const void *)my_malloc, (const void *)malloc},
    {(const void *)my_free, (const void *)free},
    {(const void *)my_realloc, (const void *)realloc},
};
#else
void *malloc(size_t n) { return my_malloc(n); }
void free(void *p) { my_free(p); }
void *realloc(void *p, size_t n) { return my_realloc(p, n); }
void *calloc(size_t n, size_t of) {
    if (of && n > SIZE_MAX / of) return errno = ENOMEM, (void *)0;
    return my_malloc(n * of);
}
/* Theirs are freed by the free above too. */
void *memalign(size_t to, size_t n) {
    void *p = __libc_memalign(to, n);
    if (p) memset(p, 0, malloc_size(p));
    return p;
}
void *aligned_alloc(size_t to, size_t n) { return memalign(to, n); }
int posix_memalign(void **p, size_t to, size_t n) { return (*p = memalign(to, n)) ? 0 : ENOMEM; }
#endif
