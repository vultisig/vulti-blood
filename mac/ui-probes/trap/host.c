/* A host with an event loop of its own, over the library. */
#include <stdint.h>
#include <stdio.h>
uint32_t uitrap_start(void), uitrap_one(uint32_t);
uint32_t blood_last_trap_code(void);
int main(int argc, char **argv) {
    (void)argv;
    if (argc > 1) {
        uint32_t r = uitrap_start();
        printf("| loop inside Blood gave %u, trap code %u\n", r, blood_last_trap_code());
        return 0;
    }
    for (uint32_t i = 1; i <= 3; i++) {
        uint32_t r = uitrap_one(i);
        printf("| gave %u, trap code %u\n", r, blood_last_trap_code());
    }
    return 0;
}
