/* The Mac app's Blood library, called from C over cases that vulti-ffi answered
 * (mac/differential). Reads them on stdin; prints one line for each function.
 *
 *   test [name ...] < cases        with names: these must all have had cases
 *
 * All of it on a stack of 512 KiB, which is what macOS gives a thread that is
 * not the main one: past it the process is killed, with no trap.
 * Prints no input and no answer: they stand for secrets. */
#include "vb_mac.h"
#include "dispatch.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t vulti_blood_thread_enter(void);
void vulti_blood_thread_leave(void);
int32_t vulti_blood_last_trap_code(void);

/* In the place of the C library's: the random bytes of the case, and after
 * them bytes that no draw takes, so that asking for more is seen. */
static const uint8_t *given; static size_t given_len; static unsigned asked, over;
int getentropy(void *to, size_t n) {
    size_t k = n < given_len ? n : given_len;
    /* A damaged argument can make a call draw that drew nothing: refused bytes for ever would never end. */
    if (k < n) over++;
    memcpy(to, given, k); memset((uint8_t *)to + k, over > 1 ? 0x5a : 0xff, n - k);
    given += k; given_len -= k; asked++;
    return 0;
}

typedef struct { const uint8_t *p, *end; } R;
static void cut(void) { puts("the cases are cut short"); exit(2); }
static void need(R *r, size_t n) { if ((size_t)(r->end - r->p) < n) cut(); }
static uint8_t r8(R *r) { need(r, 1); return *r->p++; }
static uint32_t r32(R *r) { uint32_t v; need(r, 4); memcpy(&v, r->p, 4); r->p += 4; return v; }
static uint64_t r64(R *r) { uint64_t v; need(r, 8); memcpy(&v, r->p, 8); r->p += 8; return v; }

static unsigned long cases[OPS], wrong[OPS], small[OPS], none[OPS], damaged[OPS], upset[OPS], traps;

/* Objects: the numbers the library gave, by the places the cases name them by. */
#define PLACE(v) ((v) >> 8 == 0x0B1EC70B1EC70B)
static uint64_t objects[256];
static uint64_t number(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
/* `VaultContents.list`, an answer's last field: the case names a place, with another mark when the Rust gave
 * a number it had not given before. Then no object has this one; else it is that place's. */
#define NEW_PLACE(v) ((v) >> 8 == 0x0B1EC70B1EC70C)
static int lists(int op, const uint8_t *a, int32_t n) { return !strcmp(FN[op].name, "unlocked_vault_reconcile") && n > 9 && !*a; }
static int same_list(uint64_t want, uint64_t got) {
    if (PLACE(want)) return got == objects[want & 255];
    if (!NEW_PLACE(want) || !got) return 0;
    for (int i = 0; i < 256; i++) if (objects[i] == got) return 0;
    objects[want & 255] = got;
    return 1;
}
/* How many objects the answer names: u8 0, then their places and what else it says, or the places at its end. `at`: from the
 * front when positive, from the end when not. */
static int made(const uint8_t *a, int32_t n, int32_t *at) {
    int k = 0; *at = 1;
    if (n < 9 || *a) return 0;
    while (k < 8 && 9 + 8 * k <= n && PLACE(number(a + 1 + 8 * k))) k++;
    if (k) return k;
    while (k < 8 && 9 + 8 * k <= n && PLACE(number(a + n - 8 * (k + 1)))) k++;
    *at = -8 * k;
    return k;
}

static int run(void) {
    enum { ROOM = 1 << 26, SLICES = 8 };
    uint8_t *out = malloc(ROOM), *in = NULL, *copy = malloc(ROOM); size_t room = 0;
    uint32_t len, turn = 12345;
    if (!out || !copy || vulti_blood_thread_enter() < 0) return 2;
    if (vb_mac_interface_version(out, ROOM) != 4) { puts("no interface_version"); return 1; }
    /* The last has no length: without it the case program stopped before its end. */
    int whole = 0;
    while (fread(&len, 4, 1, stdin) == 1) {
        if (!len) { whole = 1; break; }
        if (len > room) { free(in); in = malloc(room = len); }
        if (!in || fread(in, 1, len, stdin) != len) cut();
        R r = {in, in + len};
        const uint8_t *a[SLICES]; size_t n[SLICES]; uint64_t x[SLICES];
        /* 128 more: a call that changes an object the next cases look at. No argument is damaged. */
        int l = r8(&r), op = 0, once = l >> 7; l &= 127; need(&r, l);
        while (op < OPS && (strlen(FN[op].name) != (size_t)l || memcmp(FN[op].name, r.p, l))) op++;
        if (op == OPS) { printf("no function %.*s\n", l, (const char *)r.p); return 2; }
        r.p += l;
        int k = r8(&r);
        if (k != FN[op].slices) { printf("%s: other arguments\n", FN[op].name); return 2; }
        for (int i = 0; i < k; i++) { n[i] = r32(&r); need(&r, n[i]); a[i] = r.p; r.p += n[i]; }
        int xs = r8(&r);
        if (xs != FN[op].numbers) { printf("%s: other numbers\n", FN[op].name); return 2; }
        for (int i = 0; i < xs; i++) { x[i] = r64(&r); if (PLACE(x[i])) x[i] = objects[x[i] & 255]; }
        size_t rl = r32(&r); need(&r, rl); const uint8_t *random = r.p; r.p += rl;
        int32_t want = (int32_t)r32(&r);
        if (want >= 0) need(&r, want);
        cases[op]++;
        given = random; given_len = rl; asked = over = 0;
        int early = 0;
        /* A reconcile with one byte too little comes before the right one, as the app asks: told so, it has read the
         * log already, and after the right one it would read what that wrote, which no caller does. */
        if (want > 0 && !strcmp(FN[op].name, "unlocked_vault_reconcile")) {
            memset(copy, 0xA5, 64);
            int32_t s = FN[op].call(a, n, x, copy, want - 1);
            for (int i = 0; i < 64 && i < want - 1; i++) early |= copy[i] != 0xA5;
            early |= s != VB_TOO_SMALL || asked || vulti_blood_last_trap_code(); small[op]++;
        }
        int32_t got = FN[op].call(a, n, x, out, ROOM);
        int32_t from = 1; int list = lists(op, r.p, want), makes = list ? 0 : made(r.p, want, &from); if (from < 0) from += want;
        int bad = got != want || (want > 0 && (memcmp(out, r.p, list ? want - 8 : makes ? from : want) || (makes && memcmp(out + from + 8 * makes, r.p + from + 8 * makes, want - from - 8 * makes))));
        if (list && !bad) bad = !same_list(number(r.p + want - 8), number(out + want - 8));
        for (int i = 0; i < makes && !bad; i++) { objects[r.p[from + 8 * i]] = number(out + from + 8 * i); bad = !number(out + from + 8 * i); }
        /* The random bytes the Rust took, all of them and in their order. */
        /* generate_password draws a block ahead and uses it in the Rust's order: it alone may ask for more. */
        bad |= given_len != 0 || (over && strcmp(FN[op].name, "generate_password")) || (asked > 0) != (rl > 0);
        if (vulti_blood_last_trap_code()) { traps++; bad = 1; }
        if (want < 0) none[op]++;

        turn = turn * 1103515245 + 12345;
        /* One byte too little: told so, and nothing written. (A call that draws random bytes asks for the
         * most it may need, before it draws: told so as well.) */
        bad |= early;
        if (want > 0 && turn >> 16 & 1 && strcmp(FN[op].name, "unlocked_vault_reconcile")) {
            size_t show = (size_t)want - 1 < 64 ? (size_t)want - 1 : 64;
            memset(copy, 0xA5, 64); given = random; given_len = rl; asked = 0;
            int32_t s = FN[op].call(a, n, x, copy, want - 1);
            for (size_t i = 0; i < show; i++) bad |= copy[i] != 0xA5;
            small[op]++; bad |= s != VB_TOO_SMALL || asked || vulti_blood_last_trap_code();
        }
        /* Just enough (a slot that does not open may ask for more first): taken by those that work out how long the answer is before they make it. */
        static const char *exact[] = {"vault_log_to_bytes", "vault_log_summary", "vault_log_delta_for", "vault_log_delta_parts_for", "quick_store_to_bytes", "vault_slot_open"};
        for (size_t e = 0; want > 0 && e < sizeof exact / sizeof *exact; e++) if (!strcmp(FN[op].name, exact[e]) && (strcmp(exact[e], "vault_slot_open") || !r.p[0])) {
            int32_t s = FN[op].call(a, n, x, copy, want);
            bad |= s != want || memcmp(copy, r.p, want);
        }
        wrong[op] += bad;
        /* A damaged argument may be refused or read, but must not trap. */
        int w = k ? (int)(turn >> 21) % k : 0;
        if (k && !once && n[w] > 0 && n[w] <= 1 << 20 && !(turn >> 17 & 3)) {
            memcpy(copy, a[w], n[w]);
            size_t at = (turn >> 5) % n[w];
            if (turn >> 19 & 1) n[w] = at; else copy[at] ^= (uint8_t)(1 + (turn >> 9 & 254));
            a[w] = copy; given = random; given_len = rl; over = 0;
            int32_t s = FN[op].call(a, n, x, out, ROOM);
            if (makes && s >= 1 + 8 * makes && !out[0]) for (int i = 0; i < makes; i++) { uint64_t h = number(out + (from == 1 ? 1 : s - (want - from)) + 8 * i); uint8_t one; if (vb_mac_object_end(h, &one, 1) != 1) bad = 1, wrong[op]++; }
            damaged[op]++; upset[op] += !(s > 0 || s == VB_NONE || (s == -3 && want == -3)) || vulti_blood_last_trap_code();
        }
    }
    vulti_blood_thread_leave();
    if (!whole) { puts("THE CASES STOP SHORT: no result"); return 1; }
    unsigned long all = 0, bad = 0, hurt = 0;
    printf("%-28s %9s %9s %9s %9s %9s %9s\n", "function", "cases", "none", "too small", "damaged", "TRAPPED", "WRONG");
    for (int i = 0; i < OPS; i++) {
        if (!cases[i]) continue;
        printf("%-28s %9lu %9lu %9lu %9lu %9lu %9lu\n", FN[i].name, cases[i], none[i], small[i], damaged[i], upset[i], wrong[i]);
        all += cases[i]; bad += wrong[i] + upset[i]; hurt += damaged[i];
    }
    printf("%lu cases, %lu damaged arguments, %lu traps, %lu wrong\n", all, hurt, traps, bad);
    return bad != 0;
}

#define STACK (512 * 1024)
static _Alignas(65536) uint8_t stack[STACK];
static void *on_small_stack(void *r) { *(int *)r = run(); return r; }

int main(int argc, char **argv) {
    int r = 2; pthread_t t; pthread_attr_t a;
    setvbuf(stdout, NULL, _IOLBF, 0);
    memset(stack, 0xA5, STACK);
    pthread_attr_init(&a);
    if (pthread_attr_setstack(&a, stack, STACK) || pthread_create(&t, &a, on_small_stack, &r) || pthread_join(t, NULL)) return 2;
    size_t unused = 0; while (unused < STACK && stack[unused] == 0xA5) unused++;
    printf("deepest stack: %zu of %d KiB\n", (STACK - unused + 1023) / 1024, STACK / 1024);
    for (int k = 1; k < argc; k++) {
        int i = 0; while (i < OPS && strcmp(FN[i].name, argv[k])) i++;
        if (i == OPS || !cases[i]) { printf("no case of %s\n", argv[k]); r = 1; }
    }
    return r;
}
