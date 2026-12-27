// On Linux only the frames without a window run.
#include <stdint.h>
#include <stdio.h>
uint64_t probe_mode(void) { return 3; }
void probe_start(uint64_t host) { (void)host; }
void probe_note(const uint8_t *p, uint64_t n) { (void)p; (void)n; }
uint64_t probe_tick_ms(void) { return 0; }
uint64_t probe_picture(uint8_t *out, uint64_t cap) { (void)out; (void)cap; return 0; }
uint64_t probe_search(void) { return 0; }
uint64_t probe_memory_kb(void) {
    unsigned long total = 0, resident = 0;
    FILE *f = fopen("/proc/self/statm", "r");
    if (!f) return 0;
    if (fscanf(f, "%lu %lu", &total, &resident) != 2) resident = 0;
    fclose(f);
    return (uint64_t)resident * 4u;
}
uint64_t probe_unix(void) { return 17; }
