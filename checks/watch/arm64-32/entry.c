/* In the watch's program: every call by its number, so that the arguments cross as this target passes them. dispatch.h is build.sh's. */
#include "vb_mac.h"
#include "dispatch.h"
_Static_assert(sizeof(void *) == 4 && sizeof(size_t) == 4, "not arm64_32");
int32_t w32_call(uint32_t op, const uint8_t **a, const size_t *n, const uint64_t *x, uint8_t *out, size_t cap) { return FN[op].call(a, n, x, out, cap); }
int32_t vb_mac_test_clock(uint64_t, uint8_t *, size_t);
int32_t w32_clock(uint64_t which, uint8_t *out, size_t cap) { return vb_mac_test_clock(which, out, cap); }
int main(void) { return 0; }
