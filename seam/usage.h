/* The seam for vulti-core's `usage` module.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/usage/src/seam_c.rs) and the Blood port (blood/usage/seam.blood).
 * Everything crosses in caller-owned buffers; nothing is allocated across
 * the boundary and no pointer is kept after a call returns.
 *
 * What crosses:
 *   notes    A record's notes, as the vault holds them: the module's own
 *            JSON, `{"v":1,"since":<day>,"u":{"<entry id>":[<last use,
 *            Unix seconds>,<day>,<count>,...]}}`. Notes the module writes
 *            are canonical: no whitespace, keys in bytewise order.
 *   frames   Everything else. Integers are little-endian and of fixed
 *            width; a byte string is its u32 length, then its bytes; a
 *            list is its u32 count, then its items. A frame that ends
 *            early, or has bytes left over, is invalid input.
 *
 * Return value: the number of bytes written to `out` (never 0), or
 *   VB_NONE       no result (invalid input, or nothing to report)
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *
 * Rules both sides keep (harness/usage/tests):
 *   - A null pointer with length 0 is an empty input. A null pointer
 *     with any other length is the caller's error: the Rust reference
 *     returns VB_NONE, a Blood library traps (see below).
 *   - VB_NONE wins over VB_TOO_SMALL: a call with no result returns
 *     VB_NONE whatever `out_cap` is.
 *   - A buffer of exactly the result's size succeeds.
 *   - `out` must not overlap an input (a Blood library traps).
 *   - A Blood library returns 0 when a call traps; no result is 0 bytes,
 *     so 0 always means a trap. Read blood_last_trap_code() on the same
 *     thread after every call (0 is success). A trap is a failure of the
 *     port, never an answer.
 */
#ifndef VB_USAGE_H
#define VB_USAGE_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* usage::add: `prev` with this device's own uses added at `now`.
 *
 *   prev  notes, or empty for none. Notes that are not a record (not
 *         UTF-8, not JSON, not version 1, no `u` object): VB_NONE.
 *         Damage inside a record (a day, a count, a last use or a
 *         `since` that is not a whole number in its range, an entry that
 *         is not a list) is left out alone and the rest is read.
 *   own   list of { u64 use (Unix seconds); byte string entry id }.
 *         An id that is not UTF-8: VB_NONE.
 *   out   the new notes.
 *
 * VB_NONE also when nothing new was counted; the seam does not tell that
 * apart from invalid input. */
int32_t vb_usage_add(const uint8_t *prev, size_t prev_len,
                     const uint8_t *own, size_t own_len,
                     uint64_t now,
                     uint8_t *out, size_t out_cap);

/* usage::entry_usage: one entry's uses across every device's record.
 *
 *   records  list of { u8 device id; byte string notes }. Notes that are
 *            not a record are skipped, as the apps skip them.
 *   id       the entry id, UTF-8 (else VB_NONE).
 *   out      u32 total; u32 recent; u64 last use;
 *            list of u32 (the months, 12, the current one last);
 *            list of { u8 device id; u32 uses } (most uses first, then
 *            by device id). */
int32_t vb_usage_entry(const uint8_t *records, size_t records_len,
                       const uint8_t *id, size_t id_len,
                       uint64_t now,
                       uint8_t *out, size_t out_cap);

/* usage::summary: every entry's recent uses and last use.
 *
 *   records  as for vb_usage_entry.
 *   out      u8 1 when there is a `since`, else 0; u64 since (0 without);
 *            list of { byte string entry id; u32 recent; u64 last use },
 *            in bytewise order of the ids. */
int32_t vb_usage_summary(const uint8_t *records, size_t records_len,
                         uint64_t now,
                         uint8_t *out, size_t out_cap);

#endif
