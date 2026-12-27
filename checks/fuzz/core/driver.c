/* The fuzzer (checks/fuzz/README.md): libFuzzer's bytes go to vulti-ffi (fz_run, in Rust), which gives back the cases they made
 * and what the Rust answered; the same calls are then made here in Blood's library, and must answer the same.
 *
 *   FZ=<target> ./core [libFuzzer's options] corpus/<target>
 *
 * On a difference it names the function and both lengths, and shows the answers: every key and text in here is made up. */
#include "vb_mac.h"
#include "dispatch.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int32_t vulti_blood_thread_enter(void);
int32_t vulti_blood_last_trap_code(void);
/* Rust: the cases of the target's fixed part (data == NULL) or of this input. */
size_t fz_run(const char *target, const uint8_t *data, size_t len, const uint8_t **cases);
void fz_names(void);

static const uint8_t *given; static size_t given_len; static unsigned over;
int getentropy(void *to, size_t n) {
    size_t k = n < given_len ? n : given_len;
    if (k < n) over++;
    memcpy(to, given, k); memset((uint8_t *)to + k, over > 1 ? 0x5a : 0xff, n - k);
    given += k; given_len -= k;
    return 0;
}

#define PLACE(v) ((v) >> 8 == 0x0B1EC70B1EC70B)
#define NEW_PLACE(v) ((v) >> 8 == 0x0B1EC70B1EC70C)
static uint64_t objects[256], kept[256];
static uint64_t number(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static uint32_t word(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static const char *target;
static unsigned long calls[OPS], fine[OPS], all_calls;
static unsigned char *out; enum { ROOM = 1 << 26 };
/* FZ_TIME: how long each side took, and the slowest call in Blood. */
static double rust_time, blood_time, worst; static int worst_op;
static double clock_now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

static int made(const uint8_t *a, int32_t n, int32_t *at) {
    int k = 0; *at = 1;
    if (n < 9 || *a) return 0;
    while (k < 8 && 9 + 8 * k <= n && PLACE(number(a + 1 + 8 * k))) k++;
    if (k) return k;
    while (k < 8 && 9 + 8 * k <= n && PLACE(number(a + n - 8 * (k + 1)))) k++;
    *at = -8 * k;
    return k;
}
static void hex(const char *what, const uint8_t *b, int32_t n) {
    fprintf(stderr, "  %s (%d):", what, n);
    for (int32_t i = 0; i < n && i < 600; i++) fprintf(stderr, b[i] >= 32 && b[i] < 127 ? "%c" : "\\x%02x", b[i]);
    fputc('\n', stderr);
}
static void stop(const char *why, const char *name, const uint8_t *want, int32_t w, int32_t got) {
    fprintf(stderr, "FINDING %s: %s: %s\n", target, name, why);
    hex("rust ", want, w); hex("blood", out, got);
    abort();
}
static void play(const uint8_t *p, size_t len) {
    const uint8_t *end = p + len;
    while (p < end) {
        const uint8_t *r = p + 4; p = r + word(p);
        int l = *r++ & 127, op = 0;
        while (op < OPS && (strlen(FN[op].name) != (size_t)l || memcmp(FN[op].name, r, l))) op++;
        if (op == OPS) { fprintf(stderr, "no function %.*s\n", l, r); abort(); }
        r += l;
        const uint8_t *a[8]; size_t n[8]; uint64_t x[8];
        int k = *r++; if (k != FN[op].slices) { fprintf(stderr, "%s: other arguments\n", FN[op].name); abort(); }
        /* Each argument in a block of its own, so that a read past its end is seen by the address sanitizer. */
        uint8_t *own[8];
        for (int i = 0; i < k; i++) { n[i] = word(r); r += 4; own[i] = malloc(n[i] ? n[i] : 1); memcpy(own[i], r, n[i]); a[i] = own[i]; r += n[i]; }
        int xs = *r++; if (xs != FN[op].numbers) { fprintf(stderr, "%s: other numbers\n", FN[op].name); abort(); }
        for (int i = 0; i < xs; i++) { x[i] = number(r); r += 8; if (PLACE(x[i])) x[i] = objects[x[i] & 255]; }
        given_len = word(r); given = r + 4; r = given + given_len; over = 0;
        int32_t want = (int32_t)word(r); r += 4;
        double t0 = clock_now();
        int32_t got = FN[op].call(a, n, x, out, ROOM), from;
        t0 = clock_now() - t0; blood_time += t0; if (t0 > worst) worst = t0, worst_op = op;
        int trap = vulti_blood_last_trap_code();
        for (int i = 0; i < k; i++) free(own[i]);
        calls[op]++; all_calls++; if (want > 0 && !*r) fine[op]++;
        if (trap) { fprintf(stderr, "trap %d\n", trap); stop("a trap in Blood", FN[op].name, r, want, got); }
        /* The number of a list, an answer's last field: a new one is marked, another is that place's (mac/blood-ffi/test.c). */
        if (!strcmp(FN[op].name, "unlocked_vault_reconcile") && want > 9 && !*r) {
            uint64_t w = number(r + want - 8), g = got > 9 ? number(out + got - 8) : 0;
            if (got != want || memcmp(out, r, want - 8)) stop("another answer", FN[op].name, r, want, got);
            int bad = !g;
            if (NEW_PLACE(w)) { for (int i = 0; i < 256; i++) bad |= objects[i] == g; objects[w & 255] = g; } else bad |= objects[w & 255] != g;
            if (bad) stop("another list", FN[op].name, r, want, got);
            if (given_len) stop("fewer random bytes taken", FN[op].name, r, want, got);
            continue;
        }
        /* These give back what was sealed: a text that looks like the mark of an object is a text. */
        static const char *texts[] = {"vault_slot_open", "open_file", "secure_session_open", "unpack_sync", "pack_summary", "pack_delta", "ssh_agent_request"};
        int makes = 1; for (size_t i = 0; i < sizeof texts / sizeof *texts; i++) if (!strcmp(FN[op].name, texts[i])) makes = 0;
        makes = makes ? made(r, want, &from) : (from = 1, 0); if (from < 0) from += want;
        if (got != want) stop("another length", FN[op].name, r, want, got);
        if (want > 0) {
            if (memcmp(out, r, makes ? from : want) || (makes && memcmp(out + from + 8 * makes, r + from + 8 * makes, want - from - 8 * makes))) stop("another answer", FN[op].name, r, want, got);
            for (int i = 0; i < makes; i++) objects[r[from + 8 * i]] = number(out + from + 8 * i);
        }
        if (given_len) stop("fewer random bytes taken", FN[op].name, r, want, got);
    }
}
static void at_end(void) {
    fprintf(stderr, "calls %lu\n", all_calls);
    if (getenv("FZ_TIME")) fprintf(stderr, "TIME rust %.3f blood %.3f worst %.3f %s\n", rust_time, blood_time, worst, FN[worst_op].name);
    if (getenv("FZ_CALLS")) for (int i = 0; i < OPS; i++) if (calls[i]) fprintf(stderr, "%12lu %12lu  %s\n", calls[i], fine[i], FN[i].name);
}
int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc; (void)argv;
    target = getenv("FZ"); if (!target) { fprintf(stderr, "FZ=<target>:\n"); fz_names(); exit(2); }
    if (!(out = malloc(ROOM)) || vulti_blood_thread_enter() < 0) abort();
    const uint8_t *c; size_t n = fz_run(target, NULL, 0, &c);
    play(c, n); memcpy(kept, objects, sizeof kept); blood_time = worst = 0;
    atexit(at_end);
    return 0;
}
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t len) {
    double t0 = clock_now();
    const uint8_t *c; size_t n = fz_run(target, data, len, &c);
    rust_time += clock_now() - t0;
    play(c, n);
    /* What this input made and did not end; 100 to 199 are a session's lists, which it gives again for the same contents. */
    for (int i = 0; i < 256; i++) if ((i < 100 || i > 199) && objects[i] != kept[i]) { uint8_t one; if (objects[i]) vb_mac_object_end(objects[i], &one, 1); objects[i] = kept[i]; }
    return 0;
}
