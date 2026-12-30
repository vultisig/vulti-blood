#include <stdint.h>
#include <stdlib.h>
uint64_t env_cleared(void) { return 1; }
__attribute__((constructor(101))) static void clear(void) {
  static const char *const names[] = {"BLOOD_BACKTRACE", "BLOOD_PROFILE_STATS_FD", "BLOOD_PROFILE_STATS_PPID", "BLOOD_PROFILE_ALLOC_SITES", "BLOOD_PROFILE_ALLOC_SAMPLE_BYTES", "BLOOD_PROFILE_HEAP_LIVE",
    "BLOOD_RT_GUARD", "BLOOD_RT_GUARD_QUARANTINE", "BLOOD_RT_GUARD_UNDERFLOW", "BLOOD_RT_LOCKDEP", "BLOOD_RT_NOCACHE", "BLOOD_RT_SCRUB", "BLOOD_THREADS"};
  for (unsigned i = 0; i < sizeof names / sizeof *names; i++) unsetenv(names[i]);
}
