/* The Mac app's Blood library, called from C over cases that vulti-ffi answered
 * (mac/differential). Reads them on stdin; prints one line for each function.
 *
 *   test < cases
 *
 * All of it on a stack of 512 KiB, which is what macOS gives a thread that is
 * not the main one: past it the process is killed, with no trap.
 * Prints no input and no answer: they stand for secrets. */
#include "vb_mac.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t vulti_blood_thread_enter(void);
void vulti_blood_thread_leave(void);
int32_t vulti_blood_last_trap_code(void);

/* In the place of the C library's: the random bytes of the case, and after
 * them bytes that no draw takes, so that asking for more is seen. */
static const uint8_t *given; static size_t given_len; static unsigned asked;
int getentropy(void *to, size_t n) {
    size_t k = n < given_len ? n : given_len;
    memcpy(to, given, k); memset((uint8_t *)to + k, 0xff, n - k);
    given += k; given_len -= k; asked++;
    return 0;
}

typedef struct { const uint8_t *p, *end; } R;
static void need(R *r, size_t n) { if ((size_t)(r->end - r->p) < n) { puts("the cases are cut short"); exit(2); } }
static uint8_t r8(R *r) { need(r, 1); return *r->p++; }
static uint32_t r32(R *r) { uint32_t v; need(r, 4); memcpy(&v, r->p, 4); r->p += 4; return v; }
static uint64_t r64(R *r) { uint64_t v; need(r, 8); memcpy(&v, r->p, 8); r->p += 8; return v; }

#define OPS 12
static const char *NAME[OPS] = {"interface_version", "default_password_style", "generate_password", "password_strength", "parse_otpauth",
    "totp_from_secret", "totp_fixed_value", "totp_join", "totp_code", "password_health", "breach_prefixes", "change_password_url"};

static int32_t call(int op, const uint8_t **a, const size_t *n, const uint64_t *x, uint8_t *out, size_t cap) {
    switch (op) {
    case 0: return vb_mac_interface_version(out, cap);
    case 1: return vb_mac_default_password_style(out, cap);
    case 2: return vb_mac_generate_password(x[0], x[1], x[2], out, cap);
    case 3: return vb_mac_password_strength(x[0], x[1], x[2], out, cap);
    case 4: return vb_mac_parse_otpauth(a[0], n[0], out, cap);
    case 5: return vb_mac_totp_from_secret(a[0], n[0], a[1], n[1], a[2], n[2], out, cap);
    case 6: return vb_mac_totp_fixed_value(a[0], n[0], out, cap);
    case 7: return vb_mac_totp_join(a[0], n[0], a[1], n[1], out, cap);
    case 8: return vb_mac_totp_code(a[0], n[0], x[0], out, cap);
    case 9: return vb_mac_password_health(a[0], n[0], x[0], a[1], n[1], a[2], n[2], out, cap);
    case 10: return vb_mac_breach_prefixes(a[0], n[0], out, cap);
    case 11: return vb_mac_change_password_url(a[0], n[0], out, cap);
    }
    exit(2);
}

static unsigned long cases[OPS], wrong[OPS], small[OPS], none[OPS], refused[OPS], damaged, damaged_ok, traps;

static int run(void) {
    enum { ROOM = 1 << 24 };
    uint8_t *out = malloc(ROOM), *in = NULL, *copy = malloc(ROOM); size_t room = 0;
    uint32_t len, turn = 12345;
    if (vulti_blood_thread_enter() < 0) return 2;
    if (call(0, 0, 0, 0, out, ROOM) != 4 || memcmp(out, "\1\0\0\0", 4)) { puts("interface_version: not 1"); return 1; }
    while (fread(&len, 4, 1, stdin) == 1) {
        if (len > room) { free(in); in = malloc(room = len); }
        if (fread(in, 1, len, stdin) != len) { puts("the cases are cut short"); return 2; }
        R r = {in, in + len};
        const uint8_t *a[4]; size_t n[4]; uint64_t x[4];
        int op = r8(&r), k = r8(&r);
        for (int i = 0; i < k; i++) { n[i] = r32(&r); need(&r, n[i]); a[i] = r.p; r.p += n[i]; }
        int xs = r8(&r);
        for (int i = 0; i < xs; i++) x[i] = r64(&r);
        size_t rl = r32(&r); need(&r, rl); const uint8_t *random = r.p; r.p += rl;
        int32_t want = (int32_t)r32(&r);
        if (want >= 0) need(&r, want);
        cases[op]++;
        given = random; given_len = rl; asked = 0;
        int32_t got = call(op, a, n, x, out, ROOM);
        int bad = got != want || (want > 0 && memcmp(out, r.p, want));
        /* As many random bytes used as the Rust used: one request, none left. */
        if (op == 2) bad |= given_len != 0 || asked != (rl > 0);
        if (vulti_blood_last_trap_code()) { traps++; bad = 1; }
        if (want < 0) none[op]++;
        if (op != 9 && op != 10 && op != 3 && op != 1 && want > 0 && op != 6 && op != 11 && r.p[0]) refused[op]++;

        turn = turn * 1103515245 + 12345;
        /* One byte too little: told so, and nothing written. */
        if (op != 2 && want > 0 && turn >> 16 & 1) {
            memset(copy, 0xA5, 64);
            int32_t s = call(op, a, n, x, copy, want - 1);
            int untouched = 1; for (int i = 0; i < 64 && i < want - 1; i++) untouched &= copy[i] == 0xA5;
            small[op]++; bad |= s != VB_TOO_SMALL || !untouched || vulti_blood_last_trap_code();
        }
        wrong[op] += bad;
        /* A damaged frame may be refused or read, but must not trap. */
        if ((op >= 7 && op <= 10) && n[0] > 0 && n[0] <= ROOM && !(turn >> 17 & 3)) {
            memcpy(copy, a[0], n[0]); const uint8_t *was = a[0]; size_t had = n[0];
            size_t at = (turn >> 5) % n[0];
            if (turn >> 19 & 1) n[0] = at; else copy[at] ^= (uint8_t)(1 + (turn >> 9 & 254));
            a[0] = copy;
            int32_t s = call(op, a, n, x, out, ROOM);
            damaged++; damaged_ok += (s > 0 || s == VB_NONE) && !vulti_blood_last_trap_code();
            a[0] = was; n[0] = had;
        }
    }
    vulti_blood_thread_leave();
    unsigned long all = 0, bad = 0;
    printf("%-24s %9s %9s %9s %9s %9s\n", "function", "cases", "errors", "none", "too small", "WRONG");
    for (int i = 1; i < OPS; i++) {
        printf("%-24s %9lu %9lu %9lu %9lu %9lu\n", NAME[i], cases[i], refused[i], none[i], small[i], wrong[i]);
        all += cases[i]; bad += wrong[i];
        if (!cases[i]) { printf("no case of %s\n", NAME[i]); bad++; }
    }
    printf("damaged frames: %lu, answered without a trap %lu; traps %lu\n", damaged, damaged_ok, traps);
    printf("%lu cases, %lu wrong\n", all, bad + (damaged - damaged_ok));
    return bad || damaged != damaged_ok;
}

#define STACK (512 * 1024)
static _Alignas(65536) uint8_t stack[STACK];
static void *on_small_stack(void *r) { *(int *)r = run(); return r; }

int main(void) {
    int r = 2; pthread_t t; pthread_attr_t a;
    memset(stack, 0xA5, STACK);
    pthread_attr_init(&a);
    if (pthread_attr_setstack(&a, stack, STACK) || pthread_create(&t, &a, on_small_stack, &r) || pthread_join(t, NULL)) return 2;
    size_t unused = 0; while (unused < STACK && stack[unused] == 0xA5) unused++;
    printf("deepest stack: %zu of %d KiB\n", (STACK - unused + 1023) / 1024, STACK / 1024);
    return r;
}
