/* Answers that never change, remembered. EXPERIMENT.
 *
 * 1. The two calls whose answer is a constant of the core (the first and the last co-signer's id): the core is asked once, then it is remembered.
 * The app asks them at every message that names a co-signer. Both are public. */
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

/* 2. A share's device id and epoch, both public and fixed when the share is made. Each borrows the whole share from the core, some 2,800
 * instructions on arm64. So the two calls of the watch that make a share ask for both once and keep them in its object's `coming`, which only
 * a QuickKeyMemo uses otherwise: epoch * 256 + id. 0, as an id never is, or when they do not fit: the core is asked each time. */
uint32_t vw_real_method_keyshare_device_id(uint64_t h, Status *st);
uint32_t vw_real_method_keyshare_epoch(uint64_t h, Status *st);
static uint64_t keep(uint64_t h, const Status *st) {
    if (st->code || !h) return h;
    Status a = {0}, b = {0};       /* each call takes a reference of its own, and ends it */
    uint32_t id = vw_real_method_keyshare_device_id(obj_clone(h), &a), epoch = vw_real_method_keyshare_epoch(obj_clone(h), &b);
    if (a.code || b.code) { buf_free(a.err); buf_free(b.err); return h; }
    if (id && id < 256 && epoch < 1u << 24) atomic_store_explicit(&((Obj *)(uintptr_t)h)->coming, epoch << 8 | id, memory_order_relaxed);
    return h;
}
#define MADE(name, params, args) \
    uint64_t vw_real_##name params; \
    EXPORT uint64_t uniffi_vulti_ffi_fn_##name params { return keep(vw_real_##name args, st); }
MADE(constructor_keyshare_from_bytes, (Buf blob, Status *st), (blob, st))
MADE(func_enroll_cosigner, (uint8_t a, Buf b, Buf c, Status *st), (a, b, c, st))
#define KEPT(name, value) \
    EXPORT uint32_t uniffi_vulti_ffi_fn_method_keyshare_##name(uint64_t h, Status *st) { \
        unsigned v = atomic_load_explicit(&((Obj *)(uintptr_t)h)->coming, memory_order_relaxed); \
        if (!v) return vw_real_method_keyshare_##name(h, st); \
        obj_drop(h); return value; \
    }
KEPT(device_id, v & 255)
KEPT(epoch, v >> 8)
