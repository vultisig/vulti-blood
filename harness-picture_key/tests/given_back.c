/* For given_back.rs, loaded before the test program (LD_PRELOAD), glibc only: counts the blocks of half a megabyte and more that are given
 * back to the system's allocator with something still in them. What works on a picture with a key in it is to be empty by then.
 * given_back(1) begins, given_back(0) ends and says how many there were. */
#include <malloc.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

extern void __libc_free(void *);
static atomic_int on, full;

int given_back(int begin) {
    atomic_store(&on, begin);
    return begin ? (atomic_store(&full, 0), 0) : atomic_load(&full);
}

void free(void *p) {
    if (p && atomic_load_explicit(&on, memory_order_relaxed)) {
        size_t n = malloc_usable_size(p) / 8, some = 0;
        const uint64_t *q = p;
        /* The last words may be the allocator's. */
        if (n >= 1 << 16) for (size_t i = 0; i + 8 < n; i++) some += q[i] != 0;
        if (some > 100) atomic_fetch_add(&full, 1);
    }
    __libc_free(p);
}
