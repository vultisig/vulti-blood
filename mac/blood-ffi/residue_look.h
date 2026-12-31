/* What residue_emergency.c and residue_cosign.c share: the inputs and patterns
 * of residue_inputs.py, kept XORed with a mask so that the program does not
 * find its own, and the search (as residue_key.c). Prints counts, never bytes. */
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "residue_read.h"

enum { ROOM = 1 << 16, MOST = 256, BLOBS = 24, MASK = 0x5C };
static uint8_t want[MOST][16]; static char what[MOST][32]; static int kinds;
static struct { char name[24]; uint8_t *p; size_t n; } blobs[BLOBS]; static int blob_count;
static uint8_t out[ROOM];

static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }

/* The random bytes: byte j of draw c, as residue_inputs.py has them. */
static unsigned draws;
int getentropy(void *to, size_t n) { for (size_t j = 0; j < n; j++) ((uint8_t *)to)[j] = (uint8_t)((uint32_t)(256 * draws + j + 1) * 0x9E3779B1u >> 23); draws++; return 0; }

/* Lines "<name> <hex>": a pattern's name has a comma in it. Read a byte at a time: no buffer keeps them. */
static int hex1(FILE *f) { int c = fgetc(f); return c >= 'a' ? c - 87 : c >= '0' ? c - '0' : -1; }
static void load(const char *path) {
    FILE *f = fopen(path, "r"); char name[32];
    if (!f) exit(2);
    setvbuf(f, NULL, _IONBF, 0);
    while (fscanf(f, "%31s", name) == 1) {
        int is = strchr(name, ',') != NULL; size_t n = 0; uint8_t *to = is ? want[kinds] : calloc(1, ROOM);
        if (kinds == MOST || blob_count == BLOBS) { puts("too many patterns"); exit(2); }
        fgetc(f);
        for (int a; (a = hex1(f)) >= 0; n++) { if (is && n > 15) exit(2); to[n] = (uint8_t)((a << 4 | hex1(f)) ^ MASK); }
        if (is) { if (n != 16) exit(2); strcpy(what[kinds++], name); }
        else { strcpy(blobs[blob_count].name, name); blobs[blob_count].p = to; blobs[blob_count++].n = n; }
    }
    fclose(f);
}

/* An input as it is, in a place of its own, till `done`. */
typedef struct { uint8_t *p; size_t n; } In;
static In lent[8]; static int lents;
static In in(const char *name) {
    for (int i = 0; i < blob_count; i++) if (!strcmp(blobs[i].name, name)) {
        In a = {calloc(1, ROOM), blobs[i].n};
        for (size_t j = 0; j < a.n; j++) a.p[j] = blobs[i].p[j] ^ MASK;
        return lent[lents++] = a;
    }
    printf("no input %s\n", name); exit(2);
}
static void done(void) { while (lents) { lents--; wipe(lent[lents].p, ROOM); free(lent[lents].p); } wipe(out, ROOM); draws = 0; }

static int look(const char *when) {
    static char line[512]; int heap[MOST] = {0}, stack[MOST] = {0}, all = 0;
    volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    /* Which bytes a pattern starts with: most places are passed over by that alone. */
    static uint8_t starts[256]; memset(starts, 0, sizeof starts); for (int k = 0; k < kinds; k++) starts[want[k][0] ^ MASK] = 1;
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is_stack = (unsigned long)&here >= a && (unsigned long)&here < b;
        for (Mem m = mem(a, b); mem_next(&m);) for (size_t j = 0; j < m.n; j++) if (starts[m.q[j]]) for (int k = 0; k < kinds; k++) {
            const uint8_t *p = m.p + j, *q = m.q + j; (void)p; int i = 0; while (i < 16 && (q[i] ^ MASK) == want[k][i]) i++;
            if (i == 16) (is_stack ? stack : heap)[k]++;
        }
    }
    fclose(f);
    printf("  %-40s", when);
    for (int k = 0; k < kinds; k++) if (heap[k] || stack[k]) { printf(" [%s: %d off, %d on]", what[k], heap[k], stack[k]); all += heap[k] + stack[k]; }
    puts(all ? "" : " nothing");
    return all;
}

/* No longer looks for the patterns whose name starts with `names.`: sites, usernames, ids and labels, which are
 * private though no key, and which the port of the entry does not wipe (reports/mac/status.md). */
__attribute__((unused)) static void secrets_only(void) {
    int n = 0;
    for (int k = 0; k < kinds; k++) if (strncmp(what[k], "names.", 6)) { memmove(want[n], want[k], 16); memmove(what[n++], what[k], 32); }
    if (n == kinds) { puts("no names among the patterns"); exit(2); }
    kinds = n;
}

/* One more pattern: the last 16 bytes of an answer, which is a secret that no input has. Wipe the answer then. */
__attribute__((unused)) static void also(const char *name, const uint8_t *end) { if (kinds == MOST) exit(2); for (int i = 0; i < 16; i++) want[kinds][i] = end[i - 16] ^ MASK; strcpy(what[kinds++], name); }

/* The number of a new object; the inputs are done with. */
static uint64_t made(int32_t n) { uint64_t h; if (n != 9 || out[0]) { printf("not made: %d\n", (int)n); exit(1); } memcpy(&h, out + 1, 8); done(); return h; }
static void good(int32_t n) { if (n <= 0 || out[0]) { printf("not done: %d\n", (int)n); exit(1); } }
__attribute__((unused)) static void refused(int32_t n) { if (n > 0 && !out[0]) { puts("not refused"); exit(1); } done(); }
static void end(uint64_t h) { if (vb_mac_object_end(h, out, ROOM) != 1) { puts("not ended"); exit(1); } }
#define A(x) (x).p, (x).n
static void begin(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc != 2) exit(2);
    load(argv[1]);
    if (look("before anything")) exit(1);
}
