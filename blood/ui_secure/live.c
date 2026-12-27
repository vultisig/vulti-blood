// How much memory a program holds each time it prints: LD_PRELOAD=live.so program. Counts what malloc was asked for (by its usable
// size); BLOOD_RT_NOCACHE is set, so that Blood gives small blocks back instead of keeping them.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <malloc.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>
static _Atomic long live, most;
static void *(*m)(size_t), *(*r)(void *, size_t);
static void (*f)(void *);
static int (*a)(void **, size_t, size_t);
__attribute__((constructor)) static void begin(void) { setenv("BLOOD_RT_NOCACHE", "1", 1); }
static void start(void) { if (!m) { m = (void *(*)(size_t))dlsym(RTLD_NEXT, "malloc"); r = (void *(*)(void *, size_t))dlsym(RTLD_NEXT, "realloc"); f = (void (*)(void *))dlsym(RTLD_NEXT, "free"); a = (int (*)(void **, size_t, size_t))dlsym(RTLD_NEXT, "posix_memalign"); } }
static void add(void *p) { if (p) { long now = live += (long)malloc_usable_size(p); if (now > most) most = now; } }
void *malloc(size_t n) { start(); void *p = m(n); add(p); return p; }
void free(void *p) { start(); if (p) live -= (long)malloc_usable_size(p); f(p); }
void *realloc(void *p, size_t n) { start(); long was = p ? (long)malloc_usable_size(p) : 0; void *q = r(p, n); if (q || n == 0) live -= was; add(q); return q; }
int posix_memalign(void **p, size_t al, size_t n) { start(); int e = a(p, al, n); if (!e) add(*p); return e; }
ssize_t write(int fd, const void *b, size_t n) {
    if (fd == 1) { char t[96]; int k = snprintf(t, sizeof t, "  [holds %ld KiB, at most %ld KiB]\n", live / 1024, most / 1024); syscall(SYS_write, 2, t, (size_t)k); }
    return syscall(SYS_write, fd, b, n);
}
