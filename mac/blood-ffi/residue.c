/* What the library leaves of a secret in memory: how many copies there are, and
 * where, while an object lives, after it ends, and after a call that fails.
 *
 *   residue            prints counts and kinds of place, never bytes; the secrets are made up
 *
 * A copy is 16 bytes in a row of a password of 32. The program's own frames are
 * wiped before each look. A copy in pieces, in registers or in the kernel is
 * not seen. Exit 0 whatever is found: the counts are for the report. */
#include "vb_mac.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "residue_read.h"

enum { ROOM = 1 << 20, LEN = 32 };
/* The bytes of secret `s`, never stored whole but in a frame. */
static uint8_t secret(int s, int i) { if (s >= 6) return "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"[(unsigned)((i + 1) * (i + 7) * (s * 2 + 5) + 11 * i * s) % 32]; return "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789"[(unsigned)((i + 1) * (i + 7) * (s * 2 + 5) + 11 * i * s) % 56]; }

static void look(int s, const char *when) {
    static char line[512]; int heap = 0, stack = 0, freed_like = 0;
    volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is_stack = (unsigned long)&here >= a && (unsigned long)&here < b;
        const uint8_t *past = 0;      /* a copy is counted once, also where one piece ends in it */
        for (Mem m = mem(a, b); mem_next(&m);) for (size_t j = 0; j < m.n; j++) {
            const uint8_t *p = m.p + j, *q = m.q + j;
            if (p < past || *q < '2' || *q > 'z') continue;
            for (int at = 0; at + 16 <= LEN; at += 8) {
                int i = 0; while (i < 16 && q[i] == secret(s, at + i)) i++;
                if (i == 16) { is_stack ? stack++ : heap++; past = p + 16; break; }
            }
        }
    }
    (void)freed_like; fclose(f);
    printf("  %-44s %3d off the stack, %3d on it\n", when, heap, stack);
}

typedef struct { uint8_t *p; size_t n; } F;
static void u32(F *f, uint32_t v) { memcpy(f->p + f->n, &v, 4); f->n += 4; }
static void text(F *f, const char *s) { u32(f, strlen(s)); memcpy(f->p + f->n, s, strlen(s)); f->n += strlen(s); }
static void password(F *f, int s) { u32(f, LEN); for (int i = 0; i < LEN; i++) f->p[f->n++] = secret(s, i); }
static void zeros(F *f, int n) { memset(f->p + f->n, 0, n); f->n += n; }
static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }
/* The secret as the key of a one-time code: base32's letters alone, as the library keeps them. */
static void code_row(F *f, int s) { text(f, "t"); text(f, "https://bank.com/"); text(f, "me"); text(f, "pw"); text(f, ""); password(f, s); }
static void row(F *f, int s) { text(f, "t"); text(f, "https://bank.com/"); text(f, "me"); password(f, s); text(f, ""); text(f, ""); }

int main(void) {
    uint8_t *a = malloc(ROOM), *b = malloc(ROOM), *out = malloc(ROOM);
    int32_t n; uint64_t h = 0;
    if (!a || !b || !out) return 2;
    memset(a, 0, ROOM); memset(b, 0, ROOM); memset(out, 0, ROOM);

    puts("a plan from rows (LoginImport)");
    F rows = {a, 0}, none = {b, 0}; u32(&rows, 1); row(&rows, 1); u32(&none, 0);
    n = vb_mac_plan_import_rows(a, rows.n, b, none.n, 1800000000, out, ROOM); wipe(a, rows.n);
    if (n != 9 || out[0]) { puts("no plan"); return 1; }
    memcpy(&h, out + 1, 8);
    look(1, "alive");
    n = vb_mac_login_import_to_save(h, b, none.n, out, ROOM); printf("  (to_save: %d bytes)\n", (int)(n > 0)); wipe(out, ROOM);
    look(1, "after to_save");
    if (vb_mac_object_end(h, out, ROOM) != 1) return 1;
    look(1, "ended");

    puts("a plan from a file");
    F file = {a, 0}; const char *head = "url,username,password\nhttps://bank.com/,me,"; memcpy(a, head, strlen(head)); file.n = strlen(head);
    for (int i = 0; i < LEN; i++) a[file.n++] = secret(2, i);
    n = vb_mac_plan_password_import(a, file.n, b, none.n, 1800000000, out, ROOM); wipe(a, file.n);
    if (n != 9 || out[0]) { puts("no plan"); return 1; }
    memcpy(&h, out + 1, 8);
    look(2, "alive");
    if (vb_mac_login_import_wipe(h, out, ROOM) != 1) return 1;
    look(2, "wiped, not ended");
    if (vb_mac_object_end(h, out, ROOM) != 1) return 1;
    look(2, "ended");

    puts("a file that is refused (no known column)");
    file.n = 0; head = "one,two\nx,"; memcpy(a, head, strlen(head)); file.n = strlen(head);
    for (int i = 0; i < LEN; i++) a[file.n++] = secret(3, i);
    n = vb_mac_plan_password_import(a, file.n, b, none.n, 1800000000, out, ROOM); wipe(a, file.n);
    if (n != 1) return 1;
    look(3, "after the error");

    puts("rows whose frame is cut short");
    F cut = {a, 0}; u32(&cut, 2); row(&cut, 4); zeros(&cut, 3);
    n = vb_mac_plan_import_rows(a, cut.n, b, none.n, 1800000000, out, ROOM); wipe(a, cut.n);
    if (n != VB_NONE) return 1;
    look(4, "after the refusal");

    puts("a plan from rows: the key of a one-time code");
    F keys = {a, 0}; u32(&keys, 1); code_row(&keys, 6);
    n = vb_mac_plan_import_rows(a, keys.n, b, none.n, 1800000000, out, ROOM); wipe(a, keys.n);
    if (n != 9 || out[0]) { puts("no plan"); return 1; }
    memcpy(&h, out + 1, 8);
    look(6, "alive");
    if (vb_mac_object_end(h, out, ROOM) != 1) return 1;
    look(6, "ended");

    puts("a new login");
    F pw = {a, 0}; for (int i = 0; i < LEN; i++) a[pw.n++] = secret(5, i);
    const uint8_t no = 0;
    n = vb_mac_new_login((const uint8_t *)"bank.com", 8, (const uint8_t *)"me", 2, a, pw.n, b, 0, 1, &no, 1, b, 0, 1800000000, out, ROOM);
    if (n <= 0) return 1;
    wipe(a, pw.n); wipe(out, ROOM);
    look(5, "after it");
    return 0;
}
