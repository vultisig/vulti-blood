/* Built into the bindings (CFLAGS="-include .../wiped.h"), it looks into each block that the layer in C gives back: all of it must be zeros, but for
 * the two structures that hold no value of a vault. TESTS ONLY. What it found is said when the program ends. */
#include <malloc.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
__attribute__((weak, visibility("hidden"))) atomic_long WIPED[3];
__attribute__((weak, visibility("hidden"))) void wiped_say(void) { fprintf(stderr, "wiped: %ld blocks given back all zeros, %ld not\n", atomic_load(&WIPED[0]), atomic_load(&WIPED[1])); }
static __attribute__((constructor, unused)) void wiped_begin(void) { if (!atomic_exchange(&WIPED[2], 1)) atexit(wiped_say); }
static inline void wiped_free(void *v, const char *file, int line) {
    const uint8_t *p = v; size_t n = v ? malloc_usable_size(v) : 0, at = 0;
    while (at < n && !p[at]) at++;
    if (v && at == n) atomic_fetch_add(&WIPED[0], 1);
    else if (v) { if (atomic_fetch_add(&WIPED[1], 1) < 20) fprintf(stderr, "NOT WIPED: %s:%d, byte %zu of %zu\n", file, line, at, n); }
    free(v);
}
#define malloc(n) calloc(1, n)          /* so that what is not zero was written by the layer or by Blood */
#define free(p) wiped_free(p, __FILE__, __LINE__)
