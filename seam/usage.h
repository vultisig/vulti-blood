/* The seam for vulti-core's `usage` module (phase 1).
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/src/seam_c.rs) and the Blood port (blood/usage). Everything
 * crosses as UTF-8 JSON in caller-owned buffers; nothing is allocated
 * across the boundary and no pointer is kept after a call returns.
 *
 * JSON written to `out` is canonical: no whitespace, object keys in
 * bytewise order. The parity tests compare bytes.
 *
 * Return value: the number of bytes written to `out`, or
 *   VB_NONE       no result (invalid input, or nothing to report)
 *   VB_TOO_SMALL  `out_cap` is too small; nothing useful was written
 *
 * Rules both sides keep (the Rust reference's behaviour, harness/tests):
 *   - A null pointer with length 0 is an empty input; with any other
 *     length the call returns VB_NONE.
 *   - Input that is not UTF-8 returns VB_NONE.
 *   - VB_NONE wins over VB_TOO_SMALL: a call with no result returns
 *     VB_NONE whatever `out_cap` is.
 *   - A buffer of exactly the result's size succeeds. Nothing is written
 *     on VB_TOO_SMALL.
 *   - In `records`: a device id over 255, or an element that is not a
 *     pair, returns VB_NONE for the whole call; a notes object that is
 *     not a valid record is skipped. An empty `records` input (not "[]")
 *     returns VB_NONE.
 *   - `add` returns VB_NONE both for invalid input and for "nothing new
 *     was counted"; the seam does not tell them apart.
 *
 * PROVISIONAL: the argument shapes follow what Blood's FFI guide says an
 * `@export` function takes ([u8] as pointer + size_t, i32 result). Check
 * against the real toolchain before the Blood side is written.
 */
#ifndef VB_USAGE_H
#define VB_USAGE_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* usage::add. `prev`: a record's notes, or empty for none.
 * `own`: [["<entry id>", <unix seconds>], ...]. Writes the new notes;
 * VB_NONE when nothing new was counted. */
int32_t vb_usage_add(const uint8_t *prev, size_t prev_len,
                     const uint8_t *own, size_t own_len,
                     uint64_t now,
                     uint8_t *out, size_t out_cap);

/* usage::entry_usage. `records`: [[<device id>, <notes object>], ...].
 * Writes {"devices":[[id,count],...],"last_used":n,"months":[...],
 * "recent":n,"total":n}. */
int32_t vb_usage_entry(const uint8_t *records, size_t records_len,
                       const uint8_t *id, size_t id_len,
                       uint64_t now,
                       uint8_t *out, size_t out_cap);

/* usage::summary. Writes {"last_used":{id:n},"recent":{id:n},
 * "since":n|null}. */
int32_t vb_usage_summary(const uint8_t *records, size_t records_len,
                         uint64_t now,
                         uint8_t *out, size_t out_cap);

#endif
