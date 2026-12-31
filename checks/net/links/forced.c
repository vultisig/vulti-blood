/* How long a program waits for the disk: LD_PRELOAD=this FORCED=file; each fsync's and fdatasync's time, summed, is added to the file at the end of each second
   and at the end. For a test program on Linux. gcc -shared -fPIC -o forced.so forced.c -ldl */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>
static double now(void) { struct timespec t; clock_gettime(CLOCK_REALTIME, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static int timed(const char *name, int fd) {
    int (*f)(int) = (int (*)(int))dlsym(RTLD_NEXT, name); double t = now(); int r = f(fd); double e = now(); const char *to = getenv("FORCED");
    if (to) { char b[80]; int n = snprintf(b, sizeof b, "%.1f %.2f\n", e, e - t), o = open(to, O_WRONLY | O_CREAT | O_APPEND, 0600); if (o >= 0) { if (write(o, b, n)) {} close(o); } }
    return r;
}
int fsync(int fd) { return timed("fsync", fd); }
int fdatasync(int fd) { return timed("fdatasync", fd); }
