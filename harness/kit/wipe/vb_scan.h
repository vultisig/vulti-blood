/* The memory scanner of the harness crates' wipe checks: looks at all the
 * memory the process can write. Blood has its own allocator, so watching
 * malloc and free would miss most of what is left. macOS, and Linux (built
 * with -D_GNU_SOURCE: vb_kit::wipe_program).
 *
 * A check is a program of its own, so that nothing but it and the library has
 * touched its memory. Secrets must not stand in its image: make them at run
 * time (vb_secret, or a marker shifted by one letter), and keep them only
 * masked (vb_needles_of). */
#ifndef VB_SCAN_H
#define VB_SCAN_H

#ifdef __APPLE__
#include <mach/mach.h>
#include <mach/mach_vm.h>
#else
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/uio.h>
#include <unistd.h>
#endif
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>

/* What the platform does its own way: this thread's stack, a range after
 * another, a read of memory that may not be there. */
#ifdef __APPLE__
static __attribute__((unused)) void vb_stack(const char **low, const char **top) {
    *top = pthread_get_stackaddr_np(pthread_self());
    *low = *top - pthread_get_stacksize_np(pthread_self());
}

/* Calls `each` for every region the process can read and write. */
static __attribute__((unused)) void vb_writable(void (*each)(const uint8_t *p, size_t n, void *x), void *x) {
    mach_vm_address_t at = 0;
    mach_vm_size_t size;
    for (;; at += size) {
        vm_region_basic_info_data_64_t info;
        mach_msg_type_number_t c = VM_REGION_BASIC_INFO_COUNT_64;
        mach_port_t object;
        if (mach_vm_region(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &c, &object))
            return;
        if ((info.protection & 3) == 3) each((const uint8_t *)at, (size_t)size, x);
    }
}

/* Whether `n` bytes at `at` could be read into `to`. */
static __attribute__((unused)) int vb_read(const void *at, void *to, size_t n) {
    mach_vm_size_t got = 0;
    return !mach_vm_read_overwrite(mach_task_self(), (mach_vm_address_t)at, n, (mach_vm_address_t)to, &got) && got == n;
}
#else
static __attribute__((unused)) void vb_stack(const char **low, const char **top) {
    pthread_attr_t a;
    void *at = 0;
    size_t size = 0;
    if (!pthread_getattr_np(pthread_self(), &a)) {
        pthread_attr_getstack(&a, &at, &size);
        pthread_attr_destroy(&a);
    }
    *low = at;
    *top = *low + size;
}

/* The map is read whole first, into memory of this program's image, so that
 * reading it makes no region and no block. A map that does not fit ends the
 * program: a part looked through proves nothing. */
static char vb_map[1 << 20];
/* While `each` runs: whether the region is a stack, this thread's or another's
 * (Linux names only the first). Another's is 8 MiB, pthread's size, right above
 * a guard nobody may touch. What is not surely one is taken for the heap. */
static __attribute__((unused)) int vb_region_is_stack;
static __attribute__((unused)) void vb_writable(void (*each)(const uint8_t *p, size_t n, void *x), void *x) {
    int f = open("/proc/self/maps", O_RDONLY);
    size_t have = 0;
    ssize_t got;
    while (f >= 0 && have + 1 < sizeof vb_map && (got = read(f, vb_map + have, sizeof vb_map - 1 - have)) > 0) have += got;
    if (f < 0 || have + 1 >= sizeof vb_map) {
        fprintf(stderr, "vb_scan: no whole map\n");
        _exit(70);
    }
    close(f);
    vb_map[have] = 0;
    unsigned long guard = 0;
    for (char *l = vb_map; *l;) {
        char *end = strchr(l, '\n');
        unsigned long from, to;
        char may[5];
        if (sscanf(l, "%lx-%lx %4s", &from, &to, may) == 3) {
            if (end) *end = 0;
            vb_region_is_stack = strstr(l, "[stack]") || (guard == from && to - from == 8ul << 20);
            if (end) *end = '\n';
            guard = may[0] == '-' && may[1] == '-' ? to : 0;
            if (may[0] == 'r' && may[1] == 'w') each((const uint8_t *)from, to - from, x);
        }
        l = end ? end + 1 : l + strlen(l);
    }
}

static __attribute__((unused)) int vb_read(const void *at, void *to, size_t n) {
    struct iovec mine = {to, n}, its = {(void *)at, n};
    return process_vm_readv(getpid(), &mine, 1, &its, 1, 0) == (ssize_t)n;
}

/* C11's, which glibc leaves out. */
static __attribute__((unused)) int memset_s(void *p, size_t max, int c, size_t n) {
    for (size_t i = 0; i < n && i < max; i++) ((volatile unsigned char *)p)[i] = (unsigned char)c;
    return 0;
}
#endif

/* Whether a secret starts at p, with `room` bytes left in the region. */
typedef int (*vb_match)(const uint8_t *p, size_t room);

struct vb_sum {
    int (*count)(const uint8_t *p, size_t n);
    int *heap, *stack;
    const char *low, *top;
};
static __attribute__((unused)) void vb_add(const uint8_t *p, size_t n, void *x) {
    struct vb_sum *s = x;
    *((const char *)p >= s->low && (const char *)p < s->top ? s->stack : s->heap) += s->count(p, n);
}

/* Every region of memory the process can write, given to `count`: what it
 * finds on this thread's stack, and what it finds everywhere else. */
static __attribute__((unused)) void vb_regions(int (*count)(const uint8_t *p, size_t n), int *heap, int *stack) {
    struct vb_sum s = {count, heap, stack, 0, 0};
    vb_stack(&s.low, &s.top);
    *heap = *stack = 0;
    vb_writable(vb_add, &s);
}

/* The same with a test of one place: how often `match` holds. */
static __attribute__((unused)) vb_match vb_each;
static __attribute__((unused)) int vb_count_each(const uint8_t *p, size_t n) {
    int found = 0;
    for (size_t i = 0; i < n; i++) found += vb_each(p + i, n - i);
    return found;
}
static __attribute__((unused)) void vb_scan(vb_match match, int *heap, int *stack) {
    vb_each = match;
    vb_regions(vb_count_each, heap, stack);
}

/* ---- needles: every VB_WINDOW bytes in a row of each secret ----
 * (the pool writes over the start of a block it takes back, so a secret's
 * first bytes alone would miss most of what is left). */
#define VB_WINDOW 8
#define VB_MASK 0x55
#define VB_NEEDLES 2048

static __attribute__((unused)) uint8_t vb_needle[VB_NEEDLES][VB_WINDOW];
static __attribute__((unused)) uint8_t vb_first[256];
static __attribute__((unused)) int vb_needles;

static __attribute__((unused)) void vb_needles_of(const uint8_t *secret, size_t n) {
    for (size_t i = 0; i + VB_WINDOW <= n && vb_needles < VB_NEEDLES; i++) {
        for (int k = 0; k < VB_WINDOW; k++) vb_needle[vb_needles][k] = secret[i + k] ^ VB_MASK;
        vb_first[secret[i]] = 1;
        vb_needles++;
    }
}

/* The needles of a secret that is itself kept masked, byte ^ VB_MASK. */
static __attribute__((unused)) void vb_needles_of_masked(const uint8_t *masked, size_t n) {
    for (size_t i = 0; i + VB_WINDOW <= n && vb_needles < VB_NEEDLES; i++) {
        for (int k = 0; k < VB_WINDOW; k++) vb_needle[vb_needles][k] = masked[i + k];
        vb_first[masked[i] ^ VB_MASK] = 1;
        vb_needles++;
    }
}

static __attribute__((unused)) void vb_needles_clear(void) {
    vb_needles = 0;
    for (int i = 0; i < 256; i++) vb_first[i] = 0;
}

static __attribute__((unused)) int vb_match_needles(const uint8_t *p, size_t room) {
    if (room < VB_WINDOW || !vb_first[*p]) return 0;
    for (int n = 0; n < vb_needles; n++) {
        int k = 0;
        while (k < VB_WINDOW && (uint8_t)(p[k] ^ VB_MASK) == vb_needle[n][k]) k++;
        if (k == VB_WINDOW) return 1;
    }
    return 0;
}

/* `n` letters and digits of a secret, made at run time from `seed`. */
static __attribute__((unused)) void vb_secret(char *at, size_t n, uint64_t seed) {
    static const char set[] = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789";
    uint64_t x = seed * 0x9E3779B97F4A7C15u + 1;
    for (size_t i = 0; i < n; i++) {
        x ^= x << 13, x ^= x >> 7, x ^= x << 17;
        at[i] = set[x % (sizeof set - 1)];
    }
}

#endif
