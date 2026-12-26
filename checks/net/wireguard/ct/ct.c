/* One WireGuard session of the Blood tunnel (ct.blood).
 *   ct taint      under valgrind: the secrets count as undefined memory, so
 *                 each branch or address that depends on one is reported
 *   ct residue    after 1 to 8 steps: what of the secrets is left on the dead
 *                 stack and in every writable page. Places and lengths, never bytes. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <valgrind/memcheck.h>

typedef struct { const uint8_t *p; size_t n; } S;
int64_t vn_wg_session(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t,
                      const uint8_t *, size_t, const uint8_t *, size_t, uint32_t);
void vn_wg_needles(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t,
                   const uint8_t *, size_t, uint8_t *, size_t);

void vn_wg_kdf(uint32_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

enum { KA, KB, EA, EB, PSK, SECRETS, MADE = 4 + 8 * 4, ALL = SECRETS + MADE, MASK = 0x5c };
static const char *names[SECRETS + 4] = {"a's private key", "b's private key", "a's ephemeral key", "b's ephemeral key", "pre-shared key",
    "X25519 es", "X25519 ss", "X25519 ee", "X25519 se"};
/* Of the key schedule: its step, and which key of that step. The last step's
 * first and third are the session keys. */
static const char *name(int i) {
    static char b[80];
    if (i < SECRETS + 4) return names[i];
    i -= SECRETS + 4;
    snprintf(b, sizeof b, "key schedule step %d, %s", i / 4 + 1, (const char *[]){"chaining key", "inner key", "second key", "third key"}[i % 4]);
    return b;
}
static int taint, draws;
static uint8_t hidden[ALL][32]; /* xored, so that the search does not find them here */

static void show(int i, uint8_t *out) { for (int j = 0; j < 32; j++) out[j] = hidden[i][j] ^ MASK; }

void vn_public(uint8_t *p, size_t n) { if (taint) VALGRIND_MAKE_MEM_DEFINED(p, n); }
void vn_random(uint8_t *p, size_t n) {
    memset(p, 0x31 + draws, n);
    show(EA + draws % 2, p);
    if (taint) VALGRIND_MAKE_MEM_UNDEFINED(p, 32);
    draws++;
}

static uint8_t pub[2][32], packet[1280];
static int64_t __attribute__((noinline)) go(uint32_t steps) {
    uint8_t k[3][32];
    show(KA, k[0]); show(KB, k[1]); show(PSK, k[2]);
    draws = 0;
    if (taint) VALGRIND_MAKE_MEM_UNDEFINED(k, sizeof k);
    int64_t r = vn_wg_session(k[0], 32, k[1], 32, pub[0], 32, pub[1], 32, k[2], 32, packet, sizeof packet, steps);
    if (taint) VALGRIND_MAKE_MEM_DEFINED(&r, sizeof r);
    for (volatile uint8_t *p = k[0]; p < k[0] + sizeof k; p++) *p = 0;
    return r;
}

#define AREA (256 * 1024)
static void __attribute__((noinline)) paint(void) {
    volatile uint8_t a[AREA];
    for (size_t i = 0; i < AREA; i++) a[i] = 0xa5;
}

/* The dead stack below the caller, copied by a loop that calls nothing: a call would write over it. */
static uint8_t dead[AREA];
#define KEEP_DEAD() do { register volatile uint8_t *p __asm__("rsp"); \
    for (long i = 1; i <= AREA; i++) dead[AREA - i] = p[-i]; } while (0)

/* Runs of 8 bytes or more of a needle in [p, p + n). */
static void look(const uint8_t *p, size_t n, int *places, int *longest, const char *where) {
    static uint64_t want[ALL][25];
    uint8_t none[32];
    memset(none, MASK, 32);
    for (int i = 0; i < ALL; i++) for (int o = 0; o < 25; o++) memcpy(&want[i][o], hidden[i] + o, 8);
    for (size_t at = 0; at + 8 <= n;) {
        uint64_t v; size_t step = 1;
        memcpy(&v, p + at, 8);
        v ^= 0x5c5c5c5c5c5c5c5cull;
        for (int i = 0; i < ALL && step == 1; i++) for (int o = 0; o < 25; o++) if (want[i][o] == v) {
            if (!memcmp(hidden[i], none, 32)) break; /* no such key at that step */
            int l = 8;
            while (o + l < 32 && at + l < n && (p[at + l] ^ MASK) == hidden[i][o + l]) l++;
            places[i]++; if (l > longest[i]) longest[i] = l;
            if (getenv("WHERE")) printf("    %s: %s, %d bytes at %p\n", where, name(i), l, (void *)(p + at));
            step = l; break;
        }
        at += step;
    }
}

/* The search must find what is there: every secret put on the stack and left. */
static void __attribute__((noinline)) plant(void) {
    volatile uint8_t a[ALL][32];
    for (int i = 0; i < ALL; i++) for (int j = 0; j < 32; j++) a[i][j] = hidden[i][j] ^ MASK;
}

static void clean(uint8_t *p, size_t n) { for (volatile uint8_t *v = p; v < p + n; v++) *v = 0; }

/* One step of the key schedule with nothing after it that could cover its traces. */
static void __attribute__((noinline)) one_kdf(int step) {
    static const int input[8] = {-1, SECRETS, SECRETS + 1, -1, SECRETS + 2, SECRETS + 3, PSK, -1}, n[8] = {1, 2, 2, 1, 1, 1, 3, 2};
    uint8_t key[32], in[32], out[32];
    show(SECRETS + 4 + 4 * (step - 1), key);
    if (input[step] >= 0) show(input[step], in);
    vn_wg_kdf(n[step], key, 32, in, input[step] >= 0 ? 32 : 0, out, 32);
    clean(key, 32); clean(in, 32); clean(out, 32);
}

int main(int argc, char **argv) {
    taint = argc > 1 && !strcmp(argv[1], "taint");
    /* Keys made up here, none of them real. */
    uint64_t s = 0x9e3779b97f4a7c15ull;
    for (int i = 0; i < SECRETS; i++) for (int j = 0; j < 32; j++) { s ^= s << 13; s ^= s >> 7; s ^= s << 17; hidden[i][j] = s >> 32; }
    uint8_t k[SECRETS][32], made[MADE * 32];
    for (int i = 0; i < SECRETS; i++) show(i, k[i]);
    extern void vn_wg_public(const uint8_t *, size_t, uint8_t *, size_t);
    vn_wg_public(k[KA], 32, pub[0], 32); vn_wg_public(k[KB], 32, pub[1], 32);
    vn_wg_needles(k[KA], 32, k[KB], 32, k[EA], 32, k[EB], 32, k[PSK], 32, made, sizeof made);
    for (int i = 0; i < MADE; i++) for (int j = 0; j < 32; j++) hidden[SECRETS + i][j] = made[i * 32 + j] ^ MASK;
    memset(k, 0, sizeof k); memset(made, 0, sizeof made);
    __asm__ volatile("" : : "r"(k), "r"(made) : "memory");
    for (size_t i = 0; i < sizeof packet; i++) packet[i] = 7 * i;
    packet[0] = 0x45; packet[2] = 1280 >> 8; packet[3] = 1280 & 255;
    if (taint) { int64_t r = go(8); printf("inner packets: %ld\n", (long)r); return r != 3; }

    int bad = 0, found = 0, there = 0;
    uint8_t none[32];
    memset(none, MASK, 32);
    int places[ALL] = {0}, longest[ALL] = {0};
    paint(); plant();
    KEEP_DEAD();
    look(dead, AREA, places, longest, "stack");
    for (int i = 0; i < ALL; i++) { there += !!memcmp(hidden[i], none, 32); found += longest[i] == 32; }
    printf("planted %d secrets, found %d\n", there, found);
    if (found != there) bad = 1;
    for (int step = 1; step < 8; step++) if (step != 3) {
        memset(places, 0, sizeof places); memset(longest, 0, sizeof longest);
        paint(); one_kdf(step);
        KEEP_DEAD();
        look(dead, AREA, places, longest, "stack");
        int all = 0;
        for (int i = 0; i < ALL; i++) all += places[i];
        printf("after step %d of the key schedule alone: %d places on the stack\n", step + 1, all);
        for (int i = 0; i < ALL; i++) if (places[i]) printf("  %s: %d places, at most %d bytes\n", name(i), places[i], longest[i]);
        bad |= all;
    }
    for (uint32_t steps = 0; steps <= 8; steps++) {
        int places[ALL] = {0}, longest[ALL] = {0};
        paint();
        int64_t r = go(steps);
        KEEP_DEAD();
        look(dead, AREA, places, longest, "stack");
        clean(dead, AREA);
        int on_stack = 0;
        for (int i = 0; i < ALL; i++) on_stack += places[i];
        /* Every writable page but the stack. */
        FILE *f = fopen("/proc/self/maps", "r");
        char line[512];
        size_t bytes = 0;
        while (fgets(line, sizeof line, f)) {
            unsigned long a, b; char m[5];
            if (sscanf(line, "%lx-%lx %4s", &a, &b, m) != 3 || m[0] != 'r' || m[1] != 'w' || strstr(line, "[stack]") || strstr(line, "[v")) continue;
            look((uint8_t *)a, b - a, places, longest, "heap"); bytes += b - a;
        }
        fclose(f);
        int all = 0;
        for (int i = 0; i < ALL; i++) all += places[i];
        printf("after %u steps: %ld inner packets, %d places on the stack, %d elsewhere in %zu KiB\n", steps, (long)r, on_stack, all - on_stack, bytes / 1024);
        for (int i = 0; i < ALL; i++) if (places[i]) printf("  %s: %d places, at most %d bytes\n", name(i), places[i], longest[i]);
        bad |= all;
    }
    return !!bad;
}
