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
static void *all(void *none) {
    int t = op("test_trap"); static uint8_t out[64]; int codes[4] = {0};
    vulti_blood_thread_enter();
    for (int i = 0; i < 1000; i++) for (uint64_t how = 0; how < 4; how++) {
        uint64_t x[8] = {how}; memset(out, 0xa5, sizeof out); int32_t got = FN[t].call(0, 0, x, out, sizeof out), code = vulti_blood_last_trap_code();
        if (!how) check(got == 2 && out[0] == 7 && out[1] == 18 && !code, "an answer"); else { check(got == 0 && code, "a trap is told"); check(out[0] == 0xa5, "a trap writes no answer"); check(!codes[how] || codes[how] == code, "the same code each time"); codes[how] = code; }
        check(vb_mac_interface_version(out, sizeof out) == 4 && !vulti_blood_last_trap_code(), "the next call is answered");
    }
    vulti_blood_thread_leave(); printf("trap: %lu checks, %lu wrong; codes %d %d %d\n", good + bad, bad, codes[1], codes[2], codes[3]); return none;
}
int main(void) { pthread_t t; pthread_attr_t a; pthread_attr_init(&a); if (pthread_attr_setstack(&a, stack, sizeof stack) || pthread_create(&t, &a, all, 0) || pthread_join(t, 0)) return 2; return bad || !good; }
