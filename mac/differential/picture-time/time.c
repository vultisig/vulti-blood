/* The picture key timed on the machine it runs on: the app's gallery picture (2048 x 1536), a key of sevens, made and read back.
 * No real key is in it. Prints the seconds, the most memory the process held, how late a 60-times-a-second thread was woken beside
 * it (the window's place), and a number of the picture's bytes. The number is the same for every build on one system, not on every
 * system: the C library's exp, cos and the like round differently in the last place, and by that hiding can take another strength.
 * Picture 1: 57234bed8170dbd7 on Linux and Android, e8241b38f8f9b7b3 on a Mac, a strength less. The key that is read is the same
 * everywhere (checks/picture-across).
 *   time [runs, 3] [picture's number, 1] */
#include "vb_mac.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>
#define W 2048
#define H 1536
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec / 1e9; }
static atomic_int on = 1; static double worst; static int late, ticks;
static void *window(void *x) {
    while (atomic_load(&on)) {
        double t = now(); struct timespec s = {0, 16666667}; nanosleep(&s, 0);
        double over = now() - t - 1.0 / 60; ticks++;
        if (over > worst) worst = over;
        if (over > 1.0 / 60) late++;   /* a picture of the spinner missed */
    }
    return x;
}
static uint64_t number(const uint8_t *p, size_t n) { uint64_t h = 0xcbf29ce484222325u; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 0x100000001b3u; return h; }
static double most(void) { struct rusage r; getrusage(RUSAGE_SELF, &r);
#ifdef __APPLE__
    return (double)r.ru_maxrss / 1048576;
#else
    return (double)r.ru_maxrss / 1024;
#endif
}
static uint64_t handle(const uint8_t *b) { uint64_t h; memcpy(&h, b + 1, 8); return h; }
int picture_time(int runs, int which) {
    size_t n = 4 * (size_t)W * H, cap = 4u * 2048 * 2048 + 64;
    uint8_t *picture = malloc(n + 16), *out = malloc(cap), made[64], key[16]; memset(key, 7, 16);
    if (!picture || !out) return 1;
    memset(out, 0, cap);
    int got = vb_mac_emergency_gallery_picture((uint64_t)which, W, H, picture, n + 16);
    if (got < 0 || (size_t)got < n) { printf("no gallery picture: %d\n", got); return 1; }
    const uint8_t *rgba = picture + ((size_t)got - n);
    if (vb_mac_hidden_picture_from_bytes(key, 16, made, sizeof made) < 0 || made[0]) { puts("no key"); return 1; }
    uint64_t h = handle(made);
    printf("cores: %ld; before: %.0f MB\n", sysconf(_SC_NPROCESSORS_ONLN), most());
    for (int i = 0; i < runs; i++) {
        pthread_t t; atomic_store(&on, 1); worst = 0; late = ticks = 0; pthread_create(&t, 0, window, 0);
        double a = now(); int r = vb_mac_hidden_picture_hide(h, rgba, n, W, H, out, cap); double b = now();
        atomic_store(&on, 0); pthread_join(t, 0);
        if (r < 13 || out[0]) { printf("hide said %d, %d\n", r, out[0]); return 1; }
        printf("hide: %.2f s; most memory %.0f MB; the window's thread: %d of %d pictures missed, %.0f ms late at the worst; bytes %016llx\n",
            b - a, most(), late, ticks, worst * 1e3, (unsigned long long)number(out, (size_t)r));
        size_t len = (size_t)r - 13; uint32_t w2, h2; memcpy(&w2, out + r - 8, 4); memcpy(&h2, out + r - 4, 4);
        a = now(); int f = vb_mac_emergency_key_from_picture(out + 5, len, w2, h2, made, sizeof made); b = now();
        printf("read back: %.2f s, %s\n", b - a, f > 0 && !made[0] ? "a key" : "NO KEY"); fflush(stdout);
    }
    puts("done"); return 0;
}
#ifndef PICTURE_TIME_IN_APP
int main(int c, char **v) { return picture_time(c > 1 ? atoi(v[1]) : 3, c > 2 ? atoi(v[2]) : 1); }
#endif
