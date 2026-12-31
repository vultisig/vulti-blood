/* The reader of the searches (residue_read.h), tried by itself: every place of a copy is found once, wherever a piece or a page ends in it, also
 * beside memory that is not there; and nothing ends the program while another thread maps and unmaps what it reads.
 *
 *   residue_read_test [now]      prints counts; exit 1 when one is wrong. With `now` it reads where the memory lies, as the searches did: that
 *                                must end by a signal. Linux and Android. */
#include "residue_read.h"
#include <pthread.h>
#include <stdatomic.h>

static uint8_t want[16]; static int now;
/* How many copies the listed memory has; the test's own pattern is kept XORed. */
static int look(void) {
    static char line[512]; int all = 0; FILE *f = fopen("/proc/self/maps", "r"); if (!f) exit(2);
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        if (now) { for (const uint8_t *p = (void *)a; p + 16 <= (const uint8_t *)b; p++) { int i = 0; while (i < 16 && (p[i] ^ 0x5C) == want[i]) i++; all += i == 16; } continue; }
        for (Mem m = mem(a, b); mem_next(&m);) for (size_t j = 0; j < m.n; j++) { int i = 0; while (i < 16 && (m.q[j + i] ^ 0x5C) == want[i]) i++; all += i == 16; }
    }
    fclose(f); return all;
}
/* A byte at a time: a whole copy in a register gets onto the stack by itself, and then the search finds it there too, rightly. */
static void put(volatile uint8_t *to) { for (int i = 0; i < 16; i++) to[i] = want[i] ^ 0x5C; }
static atomic_int stop; static atomic_long rounds;
static void *busy(void *x) {
    enum { N = 8 << 20 };
    while (!stop) { void *p = mmap(0, N, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0); if (p == MAP_FAILED) exit(2); memset(p, 1, N); munmap(p, N); rounds++; }
    return x;
}
int main(int argc, char **argv) {
    (void)argv; now = argc > 1; for (int i = 0; i < 16; i++) want[i] = (uint8_t)(0x91 + i * 7) ^ 0x5C;
    enum { N = 3 * MEM_STEP + 5 * MEM_PAGE }; int bad = 0, n = 0;
    /* Nothing to read on either side of it: so it stays one line of the list, whatever the other thread maps. */
    uint8_t *p = mmap(0, N + 3 * 65536, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0); if (p == MAP_FAILED) return 2;
    p = (uint8_t *)(((uintptr_t)p + 2 * 65536 - 1) & ~(uintptr_t)65535); if (mprotect(p, N, PROT_READ | PROT_WRITE)) return 2;
    static const int near[] = {0, MEM_PAGE, MEM_STEP, MEM_STEP + MEM_PAGE, 2 * MEM_STEP, 3 * MEM_STEP, N};
    for (unsigned e = 0; e < sizeof near / sizeof *near; e++) for (int d = -17; d <= 1; d++) {
        int at = near[e] + d; if (at < 0 || at + 16 > N) continue;
        put(p + at);
        bad += look() != 1; n++; memset(p + at, 0, 16);
    }
    bad += look() != 0; n++;
    put(p + MEM_STEP - 8);
    pthread_t t; if (pthread_create(&t, 0, busy, 0)) return 2;
    for (int i = 0; i < 60 || (rounds < 60 && i < 100000); i++) { bad += look() != 1; n++; }
    stop = 1; pthread_join(t, 0);
    printf("the reader: %d looks, %d wrong; %ld rounds of the other thread, %llu pages that went\n", n, bad, (long)rounds, mem_gone);
    return bad != 0;
}
