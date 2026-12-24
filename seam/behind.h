/* The seam for vulti-ffi's `behind` module (docs/SPEC.md 6.36): which
 * devices of a vault have fallen behind, and which the others ask about.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-behind/src/seam_c.rs) and the Blood port (blood/behind).
 * Buffers are the caller's; nothing is allocated across the boundary and
 * no pointer is kept after a call returns.
 *
 * Return value: the number of bytes written to `out` (at least 4), or
 *   VB_NONE       an input that does not read: a frame cut short or with
 *                 bytes left over, text that is not UTF-8, a flag that is
 *                 neither 0 nor 1, `me` over 255
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the call trapped (Blood only; blood_last_trap_code())
 * VB_NONE wins over VB_TOO_SMALL. A buffer of exactly the result's size
 * succeeds. The operations themselves never fail: a well-formed input
 * always has a result.
 *
 * Layouts. Integers are little-endian. TEXT is a u32 length, then that
 * many bytes of UTF-8. A list is a u32 count, then its items, with nothing
 * between or after them.
 *
 *   BEHIND  a list of DeviceBehind: u8 id, TEXT name, u64 last_seen,
 *           u32 missing, u64 oldest_missing, u8 unknown (0 or 1)
 *   SEEN    a list of DeviceSeen: u8 id, TEXT name, u64 synced_at,
 *           u64 watermark
 *   READ    a list of: a DeviceSeen as in SEEN, u8 unknown (0 or 1)
 *   TIMES   a list of u64 (Unix seconds)
 *   ENTRIES a list of: TEXT id, TEXT username, u64 updated_at, TEXT notes
 *   DELETED a list of: TEXT id, u64 updated_at (when it was deleted)
 *
 * Order: of_devices writes in the order of its list. Every other list is
 * written sorted by device id, each device once, and the order of an input
 * changes nothing.
 */
#ifndef VB_BEHIND_H
#define VB_BEHIND_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* behind::unseen_devices, the call the apps make. `behind`: BEHIND, as
 * VaultContents.behind has it. `me`: a device id, 0 to 255. `roster`: the
 * device ids, one byte each (UniFFI's Data / ByteArray as it is).
 * Writes BEHIND: the devices to ask about. */
int32_t vb_behind_unseen_devices(const uint8_t *behind, size_t behind_len,
                                 uint64_t me,
                                 const uint8_t *roster, size_t roster_len,
                                 uint64_t now,
                                 uint8_t *out, size_t out_cap);

/* behind::of_devices, which reconcile calls. `devices`: READ. `changes`:
 * TIMES. Writes BEHIND, one for each device. */
int32_t vb_behind_of_devices(const uint8_t *devices, size_t devices_len,
                             const uint8_t *changes, size_t changes_len,
                             uint8_t *out, size_t out_cap);

/* The lines of UnlockedVault::reconcile (vulti-ffi lib.rs) that fill
 * VaultContents.devices, .watermark and .behind. `entries`: ENTRIES, four
 * fields of each live entry of the vault, bookkeeping records included, in
 * any order. `deleted`: DELETED, its deletion markers. `now`: this
 * device's clock.
 *
 * CRYPTOGRAPHY STAYS OUTSIDE: the caller opens and merges the sealed
 * records (vulti-core's reconcile) and passes what came out. No password
 * or other secret field crosses.
 *
 * Writes SEEN, then u64 watermark, then BEHIND. */
int32_t vb_behind_of_entries(const uint8_t *entries, size_t entries_len,
                             const uint8_t *deleted, size_t deleted_len,
                             uint64_t now,
                             uint8_t *out, size_t out_cap);

/* behind::unrecorded_devices. `devices`: SEEN, as VaultContents.devices has
 * it. `roster`: as above. Writes a u32 count and that many device ids, one
 * byte each: the owner's devices that never synced. */
int32_t vb_behind_unrecorded_devices(const uint8_t *devices, size_t devices_len,
                                     const uint8_t *roster, size_t roster_len,
                                     uint8_t *out, size_t out_cap);

/* behind::written_over, which seal_entry calls for a device's sync record
 * before it seals it. `notes`: the record's notes, bare UTF-8 (no length in
 * front). `held`: the updated_at of the record it replaces. Writes u64
 * updated_at, TEXT notes. */
int32_t vb_behind_written_over(uint64_t updated_at,
                               const uint8_t *notes, size_t notes_len,
                               uint64_t held,
                               uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
