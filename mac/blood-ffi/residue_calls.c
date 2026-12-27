/* What each call leaves of a short text that it is given: a text of up to 23 bytes lies in the value that has it, so a
 * plain copy of a password stays wherever it was moved from, on the stack above all.
 *
 *   residue_calls          every call that takes bytes, each argument in turn, with some few others beside it; then some
 *                          with the text inside one that reads
 *   residue_calls <call>   that one alone
 *
 * Each call is made in a process of its own, where nothing else takes and writes over a block that it gave back; and
 * then all of them for one argument after another in one process, where lists have grown and blocks are used again.
 *
 * Counts only copies that were not there before the call, with its arguments and its answer wiped and what it made ended.
 * One line for each call and argument that left any: "<call> <argument>: <off the stack> <on it>". The names of those that
 * may (`allowed`) are of arguments that are no secret; anything else fails. */
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "dispatch.h"
#ifndef _WIN32
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#endif

enum { MASK = 0x5C, KINDS = 6, ROOM = 1 << 16 };
/* A password, a code's secret, a site, a card's number, a phrase; one too long to lie in a value; masked, so that the program does not find its own. */
static const char *plain_[KINDS] = {
#include "residue_calls.h"
};
static uint8_t want[KINDS][80]; static size_t len[KINDS];
static uint8_t *out;
static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }
__attribute__((noinline)) static void clean(void) { uint8_t deep[300000]; wipe(deep, sizeof deep); __asm__ volatile("" : : "r"(deep) : "memory"); }

/* While a call runs, a block that is freed is held as it was left, and given back after the look, overwritten: else the next block may be laid
 * over a copy before anybody looks, and whether one is hangs on what ran before (reports/windows/core.md found twelve arguments so). Blood's own
 * store of small blocks is off for it, which Blood reads at its first call, while there is one thread. glibc alone; elsewhere as before. */
#ifdef __GLIBC__
#include <malloc.h>
#include <stdatomic.h>
extern void __libc_free(void *); extern void *__libc_realloc(void *, size_t);
enum { HELD = 1 << 16 };
static void *held_[HELD]; static atomic_int held, holding;
void free(void *p) { int i; if (p && holding && (i = held++) < HELD) held_[i] = p; else __libc_free(p); }
void *realloc(void *p, size_t n) {
    if (!p || !n || !holding) return __libc_realloc(p, n);
    void *q = malloc(n); size_t old = malloc_usable_size(p);
    if (q) { memcpy(q, p, old < n ? old : n); free(p); }
    return q;
}
static void hold(void) { held = 0; holding = 1; }
static void holding_off(void) { holding = 0; }
static int let_go(void) { holding = 0; int n = held < HELD ? held : HELD; for (int i = 0; i < n; i++) { wipe(held_[i], malloc_usable_size(held_[i])); __libc_free(held_[i]); } return n; }
#else
static void hold(void) {}
static void holding_off(void) {}
static int let_go(void) { return -1; }
#endif
static long none_, *all_held_ = &none_;   /* shared by the processes, once there are some */
#define all_held (*all_held_)

typedef struct { int off, on; } Found;
/* The last 16 bytes, which the allocator does not write over when it takes a block back. */
static Found look(int k) {
    static char line[512]; Found r = {0, 0}; volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    const uint8_t *w = want[k] + len[k] - 16; uint8_t first = w[0] ^ MASK;
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is = (unsigned long)&here >= a && (unsigned long)&here < b;
        const uint8_t *p = (void *)a, *e = (const uint8_t *)b - 16;
        while (p <= e && (p = memchr(p, first, e - p + 1))) { int i = 1; while (i < 16 && (p[i] ^ MASK) == w[i]) i++; if (i == 16) { if (is) r.on++; else r.off++; } p++; }
    }
    fclose(f); return r;
}

/* What stands beside the text in the other arguments. */
static const struct { const char *p; size_t n; } BESIDE[] = {{"", 0}, {"a", 1}, {"bank.com", 8}, {"\0\0\0\0", 4}, {"\0", 1}};
enum { SETS = sizeof BESIDE / sizeof *BESIDE };

static void one(int op, int arg, int k, int set, Found *worst) {
    const uint8_t *a[6]; size_t n[6]; uint64_t x[8]; uint8_t *mine = calloc(1, 96);
    for (int i = 0; i < 8; i++) x[i] = set & 1;
    for (int i = 0; i < FN[op].slices; i++) { int j = (set + i) % SETS; if (set < SETS) j = set; a[i] = (const uint8_t *)BESIDE[j].p; n[i] = BESIDE[j].n; }
    for (size_t i = 0; i < len[k]; i++) mine[i] = want[k][i] ^ MASK;
    a[arg] = mine; n[arg] = len[k];
    clean(); Found was = look(k); hold();
    int32_t got = FN[op].call(a, n, x, out, ROOM);
    uint64_t h = 0; if (got == 9 && !out[0]) memcpy(&h, out + 1, 8);
    wipe(mine, 96); wipe(out, ROOM);
    if (h) { vb_mac_object_end(h, out, ROOM); wipe(out, ROOM); }
    holding_off();
    Found is = look(k); is.off -= was.off - 1; is.on -= was.on;   /* `mine` was there before */
    all_held += let_go();
    if (is.off > worst->off) worst->off = is.off;
    if (is.on > worst->on) worst->on = is.on;
    free(mine);
}

/* `body` in a process of its own, which tells by `shared`; false when that process did not end as it should. */
static Found *shared; static int *told;
#ifndef _WIN32
#define ALONE(body) ({ fflush(stdout); pid_t c = fork(); if (!c) { body; _exit(0); } int st = -1; waitpid(c, &st, 0); st == 0; })
#else
#define ALONE(body) ({ body; 1; })
#endif

/* The text within one that reads, so that all of the call runs. `with`: the argument beside it. */
#define WIFI "\4\0\0\0wifi\1\0\0\0x\2\0\0\0\4\0\0\0ssid\1\0\0\0h\10\0\0\0password\24\0\0\0"
#define CARD "\4\0\0\0card\0\0\0\0\1\0\0\0\6\0\0\0number\23\0\0\0"
#define TEXT(s) s, sizeof s - 1
static const struct { const char *call; int k, arg; const char *before; size_t b; const char *after; size_t e; } WITHIN[] = {
    {"parse_otpauth", 1, 0, TEXT("otpauth://totp/Bank:ann?secret="), TEXT("&issuer=Bank")},
    {"wifi_from_qr", 0, 0, TEXT("WIFI:T:WPA;S:home;P:"), TEXT(";;")},
    {"plan_password_import", 0, 0, TEXT("name,url,username,password\nx,https://bank.com,ann,"), TEXT("\n")},
    {"pending_password", 0, 2, TEXT("\1\0\0\0\24\0\0\0"), TEXT("\7\0\0\0\0\0\0\0")},
    /* The long one again: of a freed block the first 16 bytes are written over, which is most of a short text. */
    {"pending_password", 5, 2, TEXT("\1\0\0\0\105\0\0\0"), TEXT("\7\0\0\0\0\0\0\0")},
    {"parse_otpauth", 5, 0, TEXT("otpauth://totp/Bank:ann?secret=GEZDGNBVGY3TQOJQ&issuer="), TEXT("")},
    {"wifi_from_qr", 5, 0, TEXT("WIFI:T:WPA;S:home;P:"), TEXT(";;")},
    {"plan_password_import", 5, 0, TEXT("name,url,username,password\nx,https://bank.com,ann,\""), TEXT("\"\n")},
    /* A long secret: at its end, and at its start, where a text that grows while it is read leaves it. */
    {"totp_from_secret", 1, 0, TEXT("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBV"), TEXT("")},
    {"totp_from_secret", 1, 0, TEXT(""), TEXT("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBV")},
    {"wifi_qr", 0, 0, TEXT(WIFI), TEXT("\0\0\0\0")},
    {"item_title", 3, 0, TEXT(CARD), TEXT("\0\0\0\0")},
    {"item_search_text", 3, 0, TEXT(CARD), TEXT("\0\0\0\0")},
};

static int within(int w, int op, Found *r) {
    int k = WITHIN[w].k; size_t b = WITHIN[w].b, n = b + len[k] + WITHIN[w].e; uint8_t *mine = calloc(1, 512);
    memcpy(mine, WITHIN[w].before, b); for (size_t i = 0; i < len[k]; i++) mine[b + i] = want[k][i] ^ MASK;
    memcpy(mine + b + len[k], WITHIN[w].after, WITHIN[w].e);
    const uint8_t *a[6] = {(const uint8_t *)"\0\0\0\0", (const uint8_t *)"\0\0\0\0", 0}; size_t l[6] = {4, 4, 0}; a[WITHIN[w].arg] = mine; l[WITHIN[w].arg] = n; uint64_t x[8] = {WITHIN[w].arg ? 0 : 1000};   /* `now`; of pending_password whether it keeps the password */
    clean(); Found was = look(k); hold();
    int32_t got = FN[op].call(a, l, x, out, ROOM); int there = got > 0 && (got != 5 || out[0]);
    uint64_t h = 0; if (got == 9 && !out[0]) memcpy(&h, out + 1, 8);
    wipe(mine, 512); wipe(out, ROOM);
    if (h) { vb_mac_object_end(h, out, ROOM); wipe(out, ROOM); }
    holding_off();
    Found is = look(k); r->off = is.off - was.off + 1; r->on = is.on - was.on;
    all_held += let_go();
    free(mine); return there;
}

int main(int argc, char **argv) {
    static const char *allowed[] = {
#include "residue_calls_allowed.h"
        NULL };
    int bad = 0, calls = 0, left = 0;
    setenv("BLOOD_RT_NOCACHE", "1", 1);
    out = calloc(1, ROOM); setvbuf(stdout, NULL, _IONBF, 0);
    for (int k = 0; k < KINDS; k++) { len[k] = strlen(plain_[k]); memcpy(want[k], plain_[k], len[k]); }
    for (int k = 0; k < KINDS; k++) { Found f = look(k); if (f.off || f.on) { printf("text %d is there before anything\n", k); return 1; } }
#ifndef _WIN32
    shared = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
#else
    shared = calloc(1, 4096);
#endif
    told = (int *)(shared + 1); all_held_ = (long *)(shared + 2);
    for (int op = 0; op < (int)OPS; op++) for (int arg = 0; arg < FN[op].slices; arg++) {
        if (argc > 1 && strcmp(argv[1], FN[op].name)) continue;
        *shared = (Found){0, 0}; calls++; int ended = 1;
#ifndef _WIN32
        for (int k = 0; k < KINDS; k++) for (int set = 0; set < 2 * SETS; set++) ended &= ALONE(one(op, arg, k, set, shared));
#endif
        ended &= ALONE(for (int k = 0; k < KINDS; k++) for (int set = 0; set < 2 * SETS; set++) one(op, arg, k, set, shared));
        Found worst = *shared;
        if (!ended) { printf("  %s %d: a process did not end as it should\n", FN[op].name, arg); bad = 1; }
        if (!worst.off && !worst.on) continue;
        char name[96]; snprintf(name, sizeof name, "%s %d", FN[op].name, arg); int ok = 0;
        size_t m = strlen(name); for (int i = 0; allowed[i]; i++) ok |= !strcmp(allowed[i], name) || (!worst.on && !strncmp(allowed[i], name, m) && !strcmp(allowed[i] + m, " freed"));   /* "freed": in a block alone, not on the stack */
        printf("  %-52s %d off, %d on%s\n", name, worst.off, worst.on, ok ? "" : "   NOT ALLOWED"); left++; bad |= !ok;
    }
    for (int w = 0; w < (int)(sizeof WITHIN / sizeof *WITHIN); w++) {
        int op = 0; while (op < (int)OPS && strcmp(FN[op].name, WITHIN[w].call)) op++;
        if (argc > 1 && strcmp(argv[1], WITHIN[w].call)) continue;
        *shared = (Found){0, 0}; *told = 0;
        int ended = op < (int)OPS && ALONE(*told = within(w, op, shared)); Found r = *shared;
        if (!ended || !*told) { printf("  %s: did not read it\n", WITHIN[w].call); bad = 1; continue; }
        if (r.off > 0 || r.on > 0) { printf("  %-52s %d off, %d on   NOT ALLOWED\n", WITHIN[w].call, r.off, r.on); bad = 1; }
    }
    printf("%d arguments of %d calls, %d left something\n", calls, (int)OPS, left);
    if (all_held >= 0) printf("%ld freed blocks were held for the look\n", all_held);
    if (all_held >= 0 && argc < 2 && all_held < 10000) { puts("Blood kept its freed blocks for itself"); bad = 1; }
    if (!bad) puts("all ended: of what is not allowed, nothing");
    return bad;
}
