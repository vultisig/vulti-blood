/* The two calls whose answer is a constant of the core (the first and the last co-signer's id): the core is asked once, then it is remembered.
 * The app asks them at every message that names a co-signer. Both are public. EXPERIMENT. */
#include "vu.h"
#define ONCE(name) \
    uint8_t vw_real_func_##name(Status *st); \
    EXPORT uint8_t uniffi_vulti_ffi_fn_func_##name(Status *st) { \
        static atomic_uint kept; unsigned v = atomic_load_explicit(&kept, memory_order_relaxed); \
        if (v) return (uint8_t)(v - 1); \
        uint8_t x = vw_real_func_##name(st); if (!st->code) atomic_store_explicit(&kept, x + 1u, memory_order_relaxed); \
        return x; \
    }
ONCE(cosigner_first_id)
ONCE(cosigner_last_id)
