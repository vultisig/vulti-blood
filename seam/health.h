/* The seam for vulti-core's `health` module (password health).
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/health/src/seam_c.rs) and the Blood port (blood/health).
 * PORTING.md, "The seam", has the rules every module shares; in short: the
 * result is the number of bytes written to `out` (never 0: 0 means a
 * trap), VB_NONE for no result, VB_TOO_SMALL when `out_cap` is too small
 * (nothing written). VB_NONE wins over VB_TOO_SMALL. Nothing is allocated
 * across the boundary and no pointer is kept.
 *
 * THESE CALLS CARRY PASSWORDS IN THE CLEAR. Never log an input or an output.
 *
 * Layouts. Integers are little-endian. `bytes`: u32 length, then the bytes.
 * `list of X`: u32 count, then each X. A frame that ends early or has bytes
 * left over is invalid. Text is UTF-8; text that is not is invalid. Any
 * invalid input is VB_NONE.
 *
 *   entries   list of bytes, each the JSON of one vault entry as Vulti
 *             stores it (serde's form of `vault::Entry`). One that serde
 *             would refuse makes the whole call VB_NONE.
 *   ranges    list of (bytes prefix, bytes reply): the breach check's
 *             replies by prefix; of a prefix given twice, the last.
 *   usage     list of bytes, each the notes of one device's use record. One
 *             that is not a record is skipped, as the apps skip it.
 *   report    list of login, then eight u32: reused, weak, no_totp, old,
 *             breached, unused, checked, at_risk.
 *   login     bytes id, u32 reused, u8 weak (0, or 1 and then bytes: the
 *             line), u8 no_totp, u8 old, u64 breaches, u32 uses,
 *             u64 unused_since.
 */
#ifndef VB_HEALTH_SEAM_H
#define VB_HEALTH_SEAM_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* health::breach_prefix. Writes the five characters, with no length. */
int32_t vb_health_breach_prefix(const uint8_t *password, size_t password_len,
                                uint8_t *out, size_t out_cap);

/* health::breach_count. Writes a u64. */
int32_t vb_health_breach_count(const uint8_t *password, size_t password_len,
                               const uint8_t *range, size_t range_len,
                               uint8_t *out, size_t out_cap);

/* health::breach_prefixes. Writes a list of bytes. */
int32_t vb_health_breach_prefixes(const uint8_t *entries, size_t entries_len,
                                  uint8_t *out, size_t out_cap);

/* health::analyze at `now` (Unix seconds). Writes a report. */
int32_t vb_health_analyze(const uint8_t *entries, size_t entries_len,
                          uint64_t now,
                          const uint8_t *ranges, size_t ranges_len,
                          uint8_t *out, size_t out_cap);

/* usage::summary of `usage` at `now`, then health::analyze_with_usage, as
 * vulti-ffi's password_health does. Writes a report. */
int32_t vb_health_analyze_with_usage(const uint8_t *entries, size_t entries_len,
                                     uint64_t now,
                                     const uint8_t *ranges, size_t ranges_len,
                                     const uint8_t *usage, size_t usage_len,
                                     uint8_t *out, size_t out_cap);

/* health::change_password_url. Writes the address, with no length; VB_NONE
 * for a host that is not usable. */
int32_t vb_health_change_password_url(const uint8_t *host, size_t host_len,
                                      uint8_t *out, size_t out_cap);

/* health::estimate_bits, which is private in the Rust, of a login without
 * words of its own: only here so that the arithmetic behind "weak" can be
 * compared. Writes a u64, in 2^-20ths of a bit. */
int32_t vb_health_estimate_bits(const uint8_t *password, size_t password_len,
                                uint8_t *out, size_t out_cap);

#endif
