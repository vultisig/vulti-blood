/* Where an object's bytes are in memory while it lives and after it ends.
 * Prints places, never bytes; the bytes are made up. */
#include "handles.h"
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* 16 of the 32 bytes at a place are a copy. What is looked for is computed, never stored. */
static int is_copy(const uint8_t *p, uint64_t seed) {
    for (int i = 0; i < 16; i++) if (p[i] != (uint8_t)((seed * (uint64_t)(2 * i + 1)) >> 24)) return 0;
    return 1;
}
static int look(uint64_t seed, const char *when) {
    char line[512]; int n = 0, heap = 0, stack = 0;
    FILE *f = fopen("/proc/self/maps", "r");
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        for (const uint8_t *p = (void *)a; p + 16 <= (const uint8_t *)b; p++)
            if (is_copy(p, seed)) { n++; if (strstr(line, "[stack]")) stack++; else heap++; }
    }
    fclose(f);
    printf("info  %s: %d copies (%d on the stack, %d elsewhere)\n", when, n, stack, heap);
    return heap;
}
int main(void) {
    int bad = 0;
    for (uint32_t wipe = 0; wipe < 2; wipe++) {
        uint64_t seed = 0x1e3779b97f4a7cu + wipe * 0x34567890abcdu, h = rh_held(seed);
        int alive = look(seed, "alive          ");
        int64_t sum = rh_held_sum(h);
        look(seed, "after a use    ");
        uint32_t ended = rh_held_end(h, wipe);
        int left = look(seed, wipe ? "box_retire_wipe" : "plain drop     ");
        int ok = h && alive >= 1 && sum > 0 && ended == 1 && rh_held_end(h, wipe) == 0 && (!wipe || left == 0);
        printf("%s  %s\n", ok ? "ok  " : "FAIL", wipe ? "after box_retire_wipe none is left off the stack" : "a plain drop, for comparison");
        bad += !ok;
    }
    return bad;
}
