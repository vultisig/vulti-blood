#include <stdint.h>
#include <stdio.h>
uint32_t uitrap_run(uint32_t times, void (*f)(uint32_t)) {
    uint32_t i = 0;
    for (; i < times; i++) f(i + 1);
    return i;
}
/* 1xx: a callback began. 2xx: its defer ran. 3xx: it got its answer. */
void uitrap_note(uint32_t what) { printf("%u ", what); fflush(stdout); }
