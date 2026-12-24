/* Looks at every block the process frees, for a secret left in it. Put under
 * check.c's process with DYLD_INSERT_LIBRARIES (macOS), so that it sees the
 * Blood library's malloc and free. */
#include <malloc/malloc.h>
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
    void *p = malloc(n);
    if (p) memset(p, 0, malloc_size(p));
    return p;
}

static void my_free(void *p) {
    look(p);
    free(p);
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

__attribute__((used, section("__DATA,__interpose"))) static struct { const void *mine, *its; } swaps[] = {
    {(const void *)my_malloc, (const void *)malloc},
    {(const void *)my_free, (const void *)free},
    {(const void *)my_realloc, (const void *)realloc},
};
