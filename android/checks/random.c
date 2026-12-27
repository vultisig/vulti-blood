/* Preloaded: the random bytes of both libraries come by here. twin.c says which are the system's. TESTS ONLY. */
#define _GNU_SOURCE
#include <errno.h>
#include <stddef.h>
#include <sys/syscall.h>
#include <sys/types.h>
#include <unistd.h>
static int (*ask)(void *, size_t, int);      /* 0: the system's; 1: given; 2: the system's, and tell */
static void (*took)(const void *, size_t);
#include <dlfcn.h>
void twin_on_random(int (*f)(void *, size_t, int)) { took = (void (*)(const void *, size_t))0; ask = f; }
void twin_on_took(void (*f)(const void *, size_t)) { took = f; }
/* flags 4, GRND_INSECURE: the seeds of the Rust's hash maps. */
ssize_t getrandom(void *p, size_t n, unsigned flags) {
    int k = ask ? ask(p, n, flags & 4) : 0;
    if (k == 1) return (ssize_t)n;
    ssize_t r = syscall(SYS_getrandom, p, n, flags);
    if (k == 2 && r > 0 && took) took(p, (size_t)r);
    return r;
}
int getentropy(void *p, size_t n) {
    if (n > 256) { errno = EIO; return -1; }
    return getrandom(p, n, 0) == (ssize_t)n ? 0 : -1;
}
