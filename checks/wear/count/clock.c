/* Preloaded into the program under qemu: its clock gives instructions, one for a nanosecond (plugin.c). So a program that prints
 * microseconds prints thousands of instructions, unchanged. TESTS ONLY. */
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
int clock_gettime(clockid_t which, struct timespec *t) {
    static volatile uint64_t *shown; (void)which;
    if (!shown) { int f = open(getenv("COUNT_FILE"), O_RDONLY); void *m = f < 0 ? MAP_FAILED : mmap(0, 4096, PROT_READ, MAP_SHARED, f, 0); if (m == MAP_FAILED) abort(); shown = m; }
    syscall(SYS_getpriority, 4242, 0);
    uint64_t n = *shown; t->tv_sec = (time_t)(n / 1000000000); t->tv_nsec = (long)(n % 1000000000);
    return 0;
}
