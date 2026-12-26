/* Copies of a 16 letter text in writable memory, the stack left out, after `keep` returned. */
#include "h.h"
#include <stdio.h>
#include <string.h>
static char text[17];
static char letter(int i) { return 'a' + (i * 7 + 3) % 26; }
static int count(void) {
    FILE *f = fopen("/proc/self/maps", "r"); char l[512]; int n = 0;
    while (fgets(l, sizeof l, f)) { unsigned long a, b; char p[5];
        if (sscanf(l, "%lx-%lx %4s", &a, &b, p) != 3 || p[0] != 'r' || p[1] != 'w' || strstr(l, "[v") || strstr(l, "[stack")) continue;
        for (const char *q = (char *)a; q + 16 <= (char *)b; q++) { int k = 0; while (k < 16 && q[k] == letter(k)) k++; n += k == 16; } }
    fclose(f); return n; }
int main(int argc, char **argv) {
    const char *how[] = {"a block of its own", "a clone of one", "short, never cloned"};
    int c = argc > 1 ? argv[1][0] - '0' : 0;
    for (int i = 0; i < 16; i++) text[i] = letter(i);
    int before = count(), kept = keep((const uint8_t *)text, 16, c);
    memset(text, 0, 16); __asm__ volatile("" : : : "memory");
    printf("%d, %s: %d records, %d copies left (before the call, the text itself: %d)\n", c, how[c], kept, count(), before);
    return 0; }
