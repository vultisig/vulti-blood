/* What the library leaves of a key share in memory (as residue.c).
 *
 *   residue_key <blob> <patterns>        both made by residue_key.py, of a share made for the test
 *
 * A pattern is 16 bytes of one form of a secret. The program keeps them XORed
 * with a mask, so that it does not find its own. Prints counts, never bytes. */
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "residue_read.h"

enum { ROOM = 1 << 20, MOST = 128 };
#define MASK 0x5C
static uint8_t want[MOST][16]; static char what[MOST][40]; static int kinds, on;

static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }

static int look(const char *when) {
    static char line[512]; int heap[MOST] = {0}, stack[MOST] = {0}, all = 0;
    volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is_stack = (unsigned long)&here >= a && (unsigned long)&here < b;
        for (mem(a, b); mem_next();) for (size_t j = 0; j < m.n; j++) for (int k = 0; k < kinds; k++) {
            const uint8_t *p = m.p + j, *q = m.q + j; (void)p; int i = 0; while (i < 16 && (q[i] ^ MASK) == want[k][i]) i++;
            if (i == 16) (is_stack ? stack : heap)[k]++;
        }
    }
    fclose(f);
    printf("  %-34s", when);
    for (int k = 0; k < kinds; k++) if (heap[k] || stack[k]) { printf(" [%s: %d off the stack, %d on it]", what[k], heap[k], stack[k]); all += heap[k] + stack[k]; }
    on = 0; for (int k = 0; k < kinds; k++) on += stack[k];
    puts(all ? "" : " nothing");
    return all;
}

int main(int argc, char **argv) {
    static uint8_t blob[ROOM], out[ROOM]; uint64_t h, h2; int32_t n; char hex[64];
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc != 3) return 2;
    FILE *f = fopen(argv[2], "r"); if (!f) return 2;
    static char own[4096]; setvbuf(f, own, _IOFBF, sizeof own);     // Android's own buffer keeps the words when it is given back
    while (kinds < MOST && fscanf(f, "%39s %63s", what[kinds], hex) == 2) {
        for (int i = 0; i < 16; i++) { unsigned v; sscanf(hex + 2 * i, "%2x", &v); want[kinds][i] = (uint8_t)v ^ MASK; }
        kinds++;
    }
    fclose(f); wipe(hex, sizeof hex); wipe(own, sizeof own);
    if (look("before anything") != 0) return 1;
    uint8_t *file = malloc(ROOM); setvbuf(f = fopen(argv[1], "rb"), NULL, _IONBF, 0);
    size_t len = fread(blob, 1, ROOM, f); fclose(f); free(file);
    if (!look("control: the blob is there")) return 1;

    n = vb_mac_key_share_from_bytes(blob, len, out, ROOM); wipe(blob, len);
    if (n != 9 || out[0]) return 1;
    memcpy(&h, out + 1, 8);
    look("alive");
    /* What each of these reads is public; the share lies on the stack while it is lent. */
    static int32_t (*const parts[])(uint64_t, uint8_t *, size_t) = { vb_mac_key_share_vault_public_key, vb_mac_key_share_device_id, vb_mac_key_share_epoch, vb_mac_key_share_members,
        vb_mac_key_share_has_emergency_key, vb_mac_key_share_is_one_device, vb_mac_key_share_sealed_key, vb_mac_key_share_public_shares, vb_mac_key_share_has_signing_root, vb_mac_key_share_signing_epoch };
    int left = 0;
    for (size_t i = 0; i < sizeof parts / sizeof *parts; i++) { if (parts[i](h, out, ROOM) <= 0) return 1; look("alive, a public part read"); left += on; }
    if (left) return 1;
    if (vb_mac_key_share_to_bytes(h, out, ROOM) <= 0) return 1;
    memcpy(blob, out + 5, len); wipe(out, ROOM); wipe(blob, len);
    look("after toBytes");
    if (vb_mac_key_share_with_sealed_key(h, (const uint8_t *)"x", 1, out, ROOM) != 9) return 1;
    memcpy(&h2, out + 1, 8);
    look("two of it");
    if (vb_mac_object_end(h2, out, ROOM) != 1 || vb_mac_object_end(h, out, ROOM) != 1) return 1;
    look("both ended");

    f = fopen(argv[1], "rb"); setvbuf(f, NULL, _IONBF, 0); len = fread(blob, 1, ROOM, f); fclose(f);
    blob[len - 2] = 'x';                                    /* damaged at its end: all secrets were read */
    n = vb_mac_key_share_from_bytes(blob, len, out, ROOM); wipe(blob, len);
    if (n <= 0 || out[0] != 1) return 1;
    look("a damaged blob, refused");
    return 0;
}
