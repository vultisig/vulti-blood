/* The library's calls by name, for examples/speed.rs: dispatch.h has them all. */
#include "vb_mac.h"
#include "dispatch.h"
#include <string.h>
int blood_op(const char *name) { for (int i = 0; i < OPS; i++) if (!strcmp(FN[i].name, name)) return i; return -1; }
int32_t blood_call(int op, const uint8_t **a, size_t *n, uint64_t *x, uint8_t *out, size_t cap) { return FN[op].call(a, n, x, out, cap); }
