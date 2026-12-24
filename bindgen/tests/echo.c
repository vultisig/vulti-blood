/* What tests/echo.toml declares: the outputs are the inputs. */
#include "vb_echo.h"
#include <string.h>

static int32_t give(const uint8_t *p, size_t n, uint8_t *out, size_t cap) {
    if (n == 0) return VB_NONE;
    if (n > cap) return VB_TOO_SMALL;
    memcpy(out, p, n);
    return (int32_t)n;
}

int32_t vb_echo_frame(const uint8_t *new, size_t new_len, uint8_t *out, size_t out_cap) {
    return give(new, new_len, out, out_cap);
}

int32_t vb_echo_numbers(uint64_t a, uint64_t b, uint64_t n, uint64_t d, uint64_t e, uint64_t w,
                        uint8_t *out, size_t out_cap) {
    uint64_t v[] = {a, b, n, d, e, w};
    return give((const uint8_t *)v, sizeof v, out, out_cap);
}

int32_t vb_echo_reply(const uint8_t *raw, size_t raw_len, const uint8_t *more, size_t more_len,
                      uint8_t *out, size_t out_cap) {
    return more_len > 0 ? give(more, more_len, out, out_cap) : give(raw, raw_len, out, out_cap);
}

int32_t vb_echo_no_args(uint8_t *out, size_t out_cap) {
    return give((const uint8_t *)"\x2a\0\0", 4, out, out_cap);
}

/* For the static test, which links a runtime of this name. */
int32_t vb_echo_thread_enter(void) { return 0; }
void vb_echo_thread_leave(void) {}
int32_t vb_echo_last_trap_code(void) { return 0; }
const char *vb_echo_last_trap_msg(void) { return ""; }
