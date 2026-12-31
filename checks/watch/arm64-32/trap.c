/* A trap inside the watch's program is an error for its caller, and the next call is answered: 1,000 times each. With loader.c. */
#include "vb_mac.h"
#include "dispatch.h"
#include <pthread.h>
#include <stdio.h>
#include <string.h>
int getentropy(void *to, size_t n) { memset(to, 7, n); return 0; }
static unsigned long good, bad; static void check(int ok, const char *what) { if (ok) good++; else if (bad++ < 10) printf("WRONG %s\n", what); }
static int op(const char *n) { for (int i = 0; i < OPS; i++) if (!strcmp(FN[i].name, n)) return i; return 0; }
static uint8_t stack[512 << 10] __attribute__((aligned(65536)));
// @scrub: the words that a call held are looked for in the stack below. Without the mark they have to be there, else the look shows nothing.
static unsigned left(uint64_t secret, const uint8_t *end) { unsigned n = 0; for (const uint64_t *p = (const uint64_t *)stack; (const uint8_t *)p < end; p++) if ((*p ^ secret) < 200) n++; return n; }
static __attribute__((noinline)) void scrub(void) {
    static const char *say[7] = {"plain", "marked", "plain, called by plain", "marked, called by marked", "plain, trap", "marked, trap", "plain, called by marked"};
    uint8_t here[8]; uint8_t *end = here - 1024; int t = op("test_scrub"); static uint8_t out[64]; unsigned most[7] = {0};
    for (uint64_t i = 1; i <= 1000; i++) for (uint64_t how = 0; how < 7; how++) {
        uint64_t x[8] = {how, i * 0x123456789abcdefull}, secret = x[1] * 0x9e3779b97f4a7c15ull, sum = 0; for (uint64_t k = 0; k < 200; k++) sum += secret ^ k; if (how == 2 || how == 3 || how == 6) sum ^= 1;
        for (volatile uint8_t *p = stack; p < end; p++) *p = 0;
        memset(out, 0xa5, sizeof out); int32_t got = FN[t].call(0, 0, x, out, sizeof out); unsigned n = left(secret, end); if (n > most[how]) most[how] = n;
        if (how < 4 || how == 6) check(got == 8 && !memcmp(out, &sum, 8), "scrub: an answer"); else check(!got && vulti_blood_last_trap_code() && out[0] == 0xa5, "scrub: a trap");
        if (how == 1 || how == 3) check(!n, "scrub: marked, and words are left"); else if (how < 4) check(n > 100, "scrub: not marked, and nothing is left: the look is blind");
    }
    printf("scrub: of 200 secret words, left at most:"); for (int i = 0; i < 7; i++) printf(" %u %s;", most[i], say[i]); printf("\n");
}
// The time of day and a sleep: the system's record of a time is 8 bytes here, and std's own is 16.
#include <time.h>
#include <stdlib.h>
extern int32_t (*w32_clock)(uint64_t, uint32_t, uint32_t);
static int32_t ask(uint64_t which, uint64_t *t) { static uint64_t at; int32_t n = w32_clock(which, (uint32_t)(uintptr_t)&at, 8); *t = at; return n; }
static void clocks(void) {
    uint64_t got, was = 0; struct timespec now; int64_t off = 0; int32_t n;
    for (int i = 0; i < 100; i++) { clock_gettime(CLOCK_REALTIME, &now); n = ask(0, &got); off = (int64_t)(got - ((uint64_t)now.tv_sec * 1000000000 + now.tv_nsec)); check(n == 8 && llabs(off) < 100000000, "clock: the time of day, to a tenth of a second"); }
    for (int i = 0; i < 100; i++) { n = ask(1, &got); check(n == 8 && got && got >= was, "clock: the monotonic one goes on"); was = got; }
    n = ask(2, &got); check(n == 8 && got >= 20000000 && got < 2000000000, "clock: a sleep of 20 ms");
    printf("clock: the time of day is off by %.3f s; a sleep of 20 ms took %.1f ms\n", off / 1e9, got / 1e6);
}
static void *all(void *none) {
    int t = op("test_trap"); static uint8_t out[64]; int codes[4] = {0};
    vulti_blood_thread_enter();
    for (int i = 0; i < 1000; i++) for (uint64_t how = 0; how < 4; how++) {
        uint64_t x[8] = {how}; memset(out, 0xa5, sizeof out); int32_t got = FN[t].call(0, 0, x, out, sizeof out), code = vulti_blood_last_trap_code();
        if (!how) check(got == 2 && out[0] == 7 && out[1] == 18 && !code, "an answer"); else { check(got == 0 && code, "a trap is told"); check(out[0] == 0xa5, "a trap writes no answer"); check(!codes[how] || codes[how] == code, "the same code each time"); codes[how] = code; }
        check(vb_mac_interface_version(out, sizeof out) == 4 && !vulti_blood_last_trap_code(), "the next call is answered");
    }
    scrub(); clocks(); vulti_blood_thread_leave(); printf("trap: %lu checks, %lu wrong; codes %d %d %d\n", good + bad, bad, codes[1], codes[2], codes[3]); return none;
}
int main(void) { pthread_t t; pthread_attr_t a; pthread_attr_init(&a); if (pthread_attr_setstack(&a, stack, sizeof stack) || pthread_create(&t, &a, all, 0) || pthread_join(t, 0)) return 2; return bad || !good; }
