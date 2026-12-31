/* What the library leaves of a setup, a reshare and an unlock in memory (as residue_key.c).
 *
 *   residue_sessions <plan>        made by residue_sessions.py
 *
 * The random bytes are the plan's, so every secret made of them is known: a pattern is 16 bytes of one form
 * of one. The program keeps patterns, draws and what one member sends another XORed with a mask, so that it
 * does not find its own. Prints counts for each kind of secret, never bytes. */
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "residue_read.h"

enum { ROOM = 1 << 17, MOST = 1200, DRAWS = 64, KINDS = 64 };
#define MASK 0x5C
static uint8_t want[MOST][16]; static int kind_of[MOST], patterns, next_of[MOST], first[256];
static char kind[KINDS][24]; static int kinds;
static uint8_t drawn[DRAWS][64]; static int lengths[DRAWS], draws, at_draw;

int getentropy(void *to, size_t n) {
    if (at_draw >= draws || (size_t)lengths[at_draw] != n) { puts("another draw than the plan's"); exit(1); }
    for (size_t i = 0; i < n; i++) ((uint8_t *)to)[i] = drawn[at_draw][i] ^ MASK;
    at_draw++;
    return 0;
}

static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }

static int look(const char *when) {
    static char line[512]; int heap[KINDS] = {0}, stack[KINDS] = {0}, all = 0;
    volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is_stack = (unsigned long)&here >= a && (unsigned long)&here < b;
        for (Mem m = mem(a, b); mem_next(&m);) for (size_t j = 0; j < m.n; j++) for (int k = first[m.q[j] ^ MASK]; k >= 0; k = next_of[k]) {
            const uint8_t *p = m.p + j, *q = m.q + j; (void)p; int i = 1; while (i < 16 && (q[i] ^ MASK) == want[k][i]) i++;
            if (i == 16) (is_stack ? stack : heap)[kind_of[k]]++;
        }
    }
    fclose(f);
    printf("%s:", when);
    for (int k = 0; k < kinds; k++) if (heap[k] || stack[k]) { printf(" [%s %d+%d]", kind[k], heap[k], stack[k]); all += heap[k] + stack[k]; }
    puts(all ? "" : " nothing");
    return all;
}

static uint8_t out[ROOM], frame[ROOM], deals[ROOM]; static size_t deals_n;
/* What each member is sent, masked. */
static uint8_t sent[4][ROOM]; static size_t sent_n[4];
static uint64_t number(int32_t n) { uint64_t h; if (n != 9 || out[0]) { printf("no object: %d\n", (int)n); exit(1); } memcpy(&h, out + 1, 8); return h; }
static void ended(uint64_t h) { if (vb_mac_object_end(h, out, ROOM) != 1) exit(1); }
static void begin(int items) { deals_n = 4; memset(deals, 0, 4); deals[0] = items; for (int m = 1; m < 4; m++) { sent_n[m] = 4; memset(sent[m], MASK, 4); sent[m][0] ^= items; } }
static void dealt(int32_t n) { if (n < 6 || out[0]) exit(1); memcpy(deals + deals_n, out + 1, n - 1); deals_n += n - 1; }
static void part(int m, int from, int32_t n) {
    if (n < 6 || out[0]) exit(1);
    sent[m][sent_n[m]++] = from ^ MASK;
    for (int i = 1; i < n; i++) sent[m][sent_n[m]++] = out[i] ^ MASK;
    wipe(out, n);
}
static size_t for_member(int m) { for (size_t i = 0; i < sent_n[m]; i++) frame[i] = sent[m][i] ^ MASK; return sent_n[m]; }

static void read_plan(const char *name) {
    char k[40], hex[200]; FILE *f = fopen(name, "r"); if (!f) exit(2);
    memset(first, -1, sizeof first);
    while (fscanf(f, "%39s %199s", k, hex) == 2) {
        int n = strlen(hex) / 2; uint8_t *to = !strcmp(k, "draw") ? drawn[draws] : want[patterns];
        for (int i = 0; i < n; i++) { unsigned v; sscanf(hex + 2 * i, "%2x", &v); to[i] = (uint8_t)v ^ MASK; }
        if (to == drawn[draws]) { lengths[draws++] = n; continue; }
        int i = 0; while (i < kinds && strcmp(kind[i], k)) i++;
        if (i == kinds) strcpy(kind[kinds++], k);
        kind_of[patterns] = i; next_of[patterns] = first[to[0]]; first[to[0]] = patterns++;
    }
    fclose(f); wipe(hex, sizeof hex);
    printf("%d patterns of %d kinds; each: off the stack + on it\n", patterns, kinds);
}

int main(int argc, char **argv) {
    static uint8_t old[ROOM], key[97]; size_t old_n; uint64_t s[4], k[4], d[3], h; int32_t n;
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc != 2) return 2;
    read_plan(argv[1]);
    if (look("before anything") != 0) return 1;
    for (int i = 0; i < 48; i++) frame[i] = drawn[0][i] ^ MASK;
    if (look("control: a draw is planted") != 2) return 1;
    wipe(frame, 48);

    for (int i = 1; i < 4; i++) s[i] = number(vb_mac_setup_session_new(i, (const uint8_t *)"c", 1, out, ROOM));
    look("three sessions alive");
    begin(3);
    for (int i = 1; i < 4; i++) {
        dealt(vb_mac_setup_session_dealing(s[i], out, ROOM));
        for (int m = 1; m < 4; m++) part(m, i, vb_mac_setup_session_share_for(s[i], m, out, ROOM));
    }
    look("after dealing and shareFor");
    /* Refused at its end: a share of the last member's that does not read, then a dealing. */
    n = for_member(1); frame[n - 1] = 'x';
    n = vb_mac_setup_session_finalize(s[1], deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); if (n <= 0 || out[0] != 1) return 1;
    look("a finalize refused, a bad share");
    n = for_member(1); deals[deals_n - 1] = 'x';
    n = vb_mac_setup_session_finalize(s[1], deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); if (n <= 0 || out[0] != 1) return 1;
    deals[deals_n - 1] = '}';
    look("a finalize refused, a bad dealing");
    n = for_member(2);
    n = vb_mac_setup_session_finalize(s[1], deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); if (n <= 0 || out[0] != 6) return 1;
    look("a finalize refused, another's shares");
    for (int i = 1; i < 4; i++) { n = for_member(i); n = vb_mac_setup_session_finalize(s[i], deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); k[i] = number(n); }
    look("three shares, three sessions");
    for (int i = 1; i < 4; i++) ended(s[i]);
    look("the sessions ended, the shares alive");
    ended(k[3]); ended(k[2]);
    look("device 1's share alone (k: the one it dealt)");
    ended(k[1]);
    look("all ended");

    /* The shares again, for the reshare. */
    at_draw = 0;
    for (int i = 1; i < 4; i++) s[i] = number(vb_mac_setup_session_new(i, (const uint8_t *)"c", 1, out, ROOM));
    for (int i = 1; i < 3; i++) { n = for_member(i); n = vb_mac_setup_session_finalize(s[i], deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); k[i] = number(n); }
    for (int i = 1; i < 4; i++) ended(s[i]);
    n = vb_mac_key_share_public_shares(k[1], out, ROOM); if (n < 6) return 1; old_n = n - 5; memcpy(old, out + 5, old_n);
    n = vb_mac_key_share_vault_public_key(k[1], out, ROOM); if (n != 101) return 1; memcpy(key, out + 4, 97);
    const uint8_t who[2] = {1, 2};
    look("two shares alive");
    for (int i = 1; i < 3; i++) d[i] = number(vb_mac_reshare_session_new(k[i], who, 2, out, ROOM));
    look("two reshares alive too");
    begin(2);
    for (int i = 1; i < 3; i++) {
        dealt(vb_mac_reshare_session_dealing(d[i], out, ROOM));
        for (int m = 1; m < 4; m++) part(m, i, vb_mac_reshare_session_share_for(d[i], m, out, ROOM));
    }
    ended(d[1]); ended(d[2]);
    look("the reshares ended, the shares alive");
    n = vb_mac_key_share_partial_unlock(k[1], key, 97, out, ROOM); if (n < 100) return 1; wipe(out, ROOM);
    look("after partialUnlock");
    ended(k[1]); ended(k[2]);
    look("all ended");
    n = for_member(3); n = vb_mac_reshare_finalize(3, old, old_n, who, 2, deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); h = number(n);
    look("a new share alive");
    ended(h);
    look("ended");
    n = for_member(3); n = vb_mac_reshare_finalize(2, old, old_n, who, 2, deals, deals_n, frame, n, out, ROOM); wipe(frame, ROOM); if (n <= 0 || out[0] != 6) return 1;
    look("a reshare's last step refused");
    n = vb_mac_setup_session_new(1, (const uint8_t *)"c", 1, out, ROOM); if (n <= 0 || out[0] != 1) return 1;
    look("a session refused at its last draw");
    return at_draw != draws;
}
