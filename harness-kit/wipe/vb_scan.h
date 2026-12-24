/* The memory scanner of the harness crates' wipe checks: looks at all the
 * memory the process can write. Blood has its own allocator, so watching
 * malloc and free would miss most of what is left. macOS only.
 *
 * A check is a program of its own, so that nothing but it and the library has
 * touched its memory. Secrets must not stand in its image: make them at run
 * time (vb_secret, or a marker shifted by one letter), and keep them only
 * masked (vb_needles_of). */
#ifndef VB_SCAN_H
#define VB_SCAN_H

#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>

/* Whether a secret starts at p, with `room` bytes left in the region. */
typedef int (*vb_match)(const uint8_t *p, size_t room);

/* Every region of memory the process can write, given to `count`: what it
 * finds on this thread's stack, and what it finds everywhere else. */
static __attribute__((unused)) void vb_regions(int (*count)(const uint8_t *p, size_t n), int *heap, int *stack) {
    char *top = pthread_get_stackaddr_np(pthread_self());
    char *low = top - pthread_get_stacksize_np(pthread_self());
    mach_vm_address_t at = 0;
    mach_vm_size_t size;
    *heap = *stack = 0;
    for (;; at += size) {
        vm_region_basic_info_data_64_t info;
        mach_msg_type_number_t c = VM_REGION_BASIC_INFO_COUNT_64;
        mach_port_t object;
        if (mach_vm_region(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &c, &object))
            return;
        if ((info.protection & 3) != 3) continue;
        *((char *)at >= low && (char *)at < top ? stack : heap) += count((const uint8_t *)at, (size_t)size);
    }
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
