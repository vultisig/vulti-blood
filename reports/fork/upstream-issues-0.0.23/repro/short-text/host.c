/* Copies of a 16 letter text in writable memory after `keep` returned. */
#include "h.h"
#include <stdio.h>
#include <string.h>
static char text[17];
static int count(void) {
    FILE *f = fopen("/proc/self/maps", "r"); char l[512]; int n = 0;
    while (fgets(l, sizeof l, f)) { unsigned long a, b; char p[5];
        if (sscanf(l, "%lx-%lx %4s", &a, &b, p) != 3 || p[0] != 'r' || p[1] != 'w' || strstr(l, "[v") || strstr(l, "[stack")) continue;
        for (const char *q = (char *)a; q + 16 <= (char *)b; q++) { int k = 0; while (k < 16 && q[k] == 'a' + (k * 7 + 3) % 26) k++; n += k == 16; } }
    fclose(f); return n; }
int main(void) {
    for (int c = 0; c < 2; c++) { for (int i = 0; i < 16; i++) text[i] = 'a' + (i * 7 + 3) % 26;
        keep((const uint8_t *)text, 16, c); memset(text, 0, 16); __asm__ volatile("" : : : "memory");
        printf("%s: %d copies left off the stack\n", c ? "cloned" : "own block", count()); }
    return 0; }
