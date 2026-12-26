/* What the simulator runs: see run.sh. */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
extern uint64_t roots_probe(uint8_t *out, size_t len);
int main(void) {
    char b[256];
    uint64_t n = roots_probe((uint8_t *)b, sizeof b);
    printf("%.*s\n", (int)n, b);
    return 0;
}
