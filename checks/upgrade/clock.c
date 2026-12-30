// The time of day as the controller says, for the whole program (LD_PRELOAD): two versions then open a vault in one and the same instant.
// $VULTI_CLOCK is a file of two int64, in ms: [0] the time it stands at, or 0; [1] what is added to the real time while it runs.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
static volatile int64_t *said;
__attribute__((constructor)) static void start(void) {
    const char *f = getenv("VULTI_CLOCK"); int fd = f ? open(f, O_RDONLY) : -1;
    if (fd >= 0) { void *p = mmap(0, 16, PROT_READ, MAP_SHARED, fd, 0); if (p != MAP_FAILED) said = p; close(fd); }
}
int clock_gettime(clockid_t c, struct timespec *t) {
    static int (*real)(clockid_t, struct timespec *);
    if (!real) real = (int (*)(clockid_t, struct timespec *))dlsym(RTLD_NEXT, "clock_gettime");
    int r = real ? real(c, t) : (int)syscall(SYS_clock_gettime, c, t);
    if (r || !said || (c != CLOCK_REALTIME && c != CLOCK_REALTIME_COARSE)) return r;
    int64_t at = said[0] ? said[0] : (int64_t)t->tv_sec * 1000 + t->tv_nsec / 1000000 + said[1];
    t->tv_sec = at / 1000; t->tv_nsec = (at % 1000) * 1000000; return 0;
}
time_t time(time_t *o) { struct timespec t; clock_gettime(CLOCK_REALTIME, &t); if (o) *o = t.tv_sec; return t.tv_sec; }
int gettimeofday(struct timeval *restrict v, void *restrict z) { (void)z; struct timespec t; clock_gettime(CLOCK_REALTIME, &t); v->tv_sec = t.tv_sec; v->tv_usec = t.tv_nsec / 1000; return 0; }
