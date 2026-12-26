/* What an app would see: traps, callbacks, stacks, state, cost of a call. */
#include "runs.h"
#include <malloc.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int bad;
#define CHECK(c, ...) do { int ok_ = (c); printf("%s  ", ok_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); puts(""); bad += !ok_; } while (0)

/* Requests for rt_serve: keep 5, keep 6, sum / 2, and at the end a stop or a trap. */
static uint64_t seen[8]; static int step;
static int32_t serve(int ends_well, const uint8_t *a, uint8_t *req) {
    static const uint8_t todo[][2] = {{1, 5}, {1, 6}, {9, 2}};
    memcpy(&seen[step], a, 8);
    if (step == 3) { if (ends_well) return -1; req[0] = 9; req[1] = 0; step++; return 2; }
    memcpy(req, todo[step++], 2);
    return 2;
}

int32_t host_ask(uint64_t ctx, const uint8_t *q, size_t ql, uint8_t *a, size_t al) {
    if (ctx == 10 || ctx == 11) return serve(ctx == 10, q, a);
    if (ctx == 1) { memcpy(a, q, ql < al ? ql : al); return (int32_t)ql; }
    if (ctx == 2) return (int32_t)rt_empty(41);              /* back in, all well */
    rt_divide(0);                                             /* back in, and it traps */
    a[0] = (uint8_t)blood_last_trap_code();
    return 77;
}
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e9 + t.tv_nsec; }
static void *plain(void *p) { *(uint64_t *)p = rt_empty(1); return p; }  /* no blood_thread_enter */
static void *trapped(void *p) { rt_divide(0); *(int *)p = (int)blood_last_trap_code(); return p; }
static void *deep(void *p) { rt_deep(*(uint64_t *)p); return p; }
static size_t kb(void) { long r = 0, x; FILE *f = fopen("/proc/self/statm", "r"); if (fscanf(f, "%ld %ld", &x, &r) != 2) r = 0; fclose(f); return (size_t)r * 4; }

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    CHECK(rt_divide(4) == 25 && blood_last_trap_code() == 0, "a call that goes well leaves trap code 0");
    uint64_t r = rt_divide(0);
    CHECK(r == 0 && blood_last_trap_code() != 0, "a trap returns 0, code %u; the program goes on", (unsigned)blood_last_trap_code());
    CHECK(rt_divide(5) == 20 && blood_last_trap_code() == 0, "the next call works, and clears the code");

    uint8_t a[8] = {0};
    CHECK(rt_ask(1, (const uint8_t *)"hello", 5, a, 8) == 5 && !memcmp(a, "hello", 5), "Blood calls a C function of the host");
    CHECK(rt_ask(2, a, 1, a + 4, 4) == 42, "which may call Blood again");
    int32_t n = rt_ask(3, a, 1, a + 4, 4);
    printf("info  a trap in that inner call: the host saw code %d, the outer call returned %d, code after it %u\n", a[4], n, (unsigned)blood_last_trap_code());

    pthread_t t; uint64_t v = 0; int code = 0;
    pthread_create(&t, 0, plain, &v); pthread_join(t, 0);
    CHECK(v == 2, "a thread Blood did not make may call without blood_thread_enter");
    rt_divide(5);
    pthread_create(&t, 0, trapped, &code); pthread_join(t, 0);
    CHECK(code != 0 && blood_last_trap_code() == 0, "the trap record is the thread's own");

    runs_Held h = {0}; uint8_t key[32] = {9};
    CHECK(rt_use(&h, 1) == 0 && rt_hold(&h, key, 32) == 1 && rt_use(&h, 1) == 10 && rt_use(&h, 1) == 11, "state in a block of the caller's lives across calls");
    r = rt_use(&h, 0);
    CHECK(r == 0 && h.uses == 3, "a trap half way leaves that state half changed (uses is %d)", (int)h.uses);

    step = 0;
    r = (uint64_t)rt_serve(10);
    CHECK(r == 1 && seen[1] == 5 && seen[2] == 11 && seen[3] == 5, "an export that stays keeps state on Blood's heap between requests");
    step = 0;
    r = (uint64_t)rt_serve(11);
    CHECK(r == 0 && blood_last_trap_code() != 0, "a trap ends it, and its state with it");

    size_t before = kb();
    for (int i = 0; i < 200; i++) rt_trap_holding(1 << 20, 0);
    size_t after = kb();
    printf("info  200 traps holding 1 MiB each: resident memory grew by %zu KiB\n", after - before);

    /* A stack too small, in a child. */
    for (int k = 0; k < 2; k++) {
        pid_t p = fork();
        if (!p) {
            uint64_t depth = k ? 100000 : 500; pthread_attr_t at; pthread_attr_init(&at); pthread_attr_setstacksize(&at, 512 * 1024);
            pthread_create(&t, &at, deep, &depth); pthread_join(t, 0); _exit(0);
        }
        int st; waitpid(p, &st, 0);
        printf("info  %s on a 512 KiB stack: %s %d\n", k ? "too deep" : "500 deep", WIFSIGNALED(st) ? "killed by signal" : "exit", WIFSIGNALED(st) ? WTERMSIG(st) : WEXITSTATUS(st));
    }

    enum { N = 20000000 };
    for (int entered = 0; entered < 2; entered++) {
        if (entered) blood_thread_enter();
        double best = 1e18; volatile uint64_t s = 0;
        for (int k = 0; k < 5; k++) { double t0 = now(); for (int i = 0; i < N / 5; i++) s += rt_empty(i); double d = (now() - t0) / (N / 5); if (d < best) best = d; }
        printf("info  an empty export: %.1f ns a call%s\n", best, entered ? " after blood_thread_enter" : "");
        if (entered) blood_thread_leave();
    }
    printf(bad ? "%d FAILED\n" : "all checks passed\n", bad);
    return bad != 0;
}
