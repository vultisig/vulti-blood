/* The seam for vulti-core's `idscan` module: text found in a photo of an
 * ID, turned into the fields of an identity item.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/idscan/src/seam_c.rs) and the Blood port (blood/idscan).
 * Caller-owned buffers; nothing is allocated across the boundary and no
 * pointer is kept after a call returns.
 *
 * Framing: integers are little-endian u32. A byte string is its u32 length,
 * then the bytes. All text is UTF-8.
 *
 *   LINES   u32 count, then that many byte strings, then nothing more.
 *   ITEM    u8  1 (the tag: an item)
 *           byte string: kind ("identity")
 *           byte string: title
 *           u32 count of fields, then for each, in bytewise order of the
 *           keys: byte string key, byte string value
 *           (item.rs's `folder` is not here: a scan always leaves it empty)
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       no item found, or invalid input: LINES that do not frame
 *                 exactly, or text that is not UTF-8
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the operation failed: a Blood trap or a Rust panic. No
 *                 input does this; the tests fail on one.
 *
 * VB_NONE wins over VB_TOO_SMALL. A null pointer with length 0 is an empty
 * input (for LINES that is invalid: an empty list is a count of 0).
 *
 * A two-digit year's century comes from `now`, seconds since 1970 (UTC): a
 * birth date is the latest such day not after it, an expiry the latest such
 * year at most 50 years ahead. A time before 2026 is taken as 1 January 2026.
 *
 * The buffers hold personal data: the caller wipes them. The library wipes
 * the copies it makes.
 */
#ifndef VB_IDSCAN_H
#define VB_IDSCAN_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* idscan::from_mrz_lines_at. `lines`: LINES. Writes an ITEM. */
int32_t vb_idscan_mrz(const uint8_t *lines, size_t lines_len, uint64_t now,
                      uint8_t *out, size_t out_cap);

/* idscan::from_aamva. `text`: the barcode's text, as it is. Writes an ITEM. */
int32_t vb_idscan_aamva(const uint8_t *text, size_t text_len,
                        uint8_t *out, size_t out_cap);

/* idscan::from_printed_text. `front`, `back`: LINES each. Writes an ITEM. */
int32_t vb_idscan_printed(const uint8_t *front, size_t front_len,
                          const uint8_t *back, size_t back_len,
                          uint8_t *out, size_t out_cap);

#endif
