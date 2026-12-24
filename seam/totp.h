/* The seam for vulti-core's `totp` module.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-totp/src/seam_c.rs) and the Blood port (blood/totp). Buffers
 * are the caller's; nothing is allocated across the boundary and no
 * pointer is kept after a call returns. Inputs hold one-time-code
 * secrets: neither side prints or logs them, and what a call allocates is
 * wiped before it is freed. The inputs and `out` are the caller's to wipe.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       no result: an input that does not read, or
 *                 Error::BadOtpauth, or None
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the call trapped (Blood only; blood_last_trap_code())
 *
 * An error with something to say is a result of one byte (no other result
 * but vb_totp_is_owner_marker's is that short):
 *   2  Error::CodeNeedsTwoDevices   (code_at)
 *   3  Error::CodeWithOwner         (code_at)
 *   4  Error::CodeNotSupported      (parse_otpauth)
 *
 * TEXT inputs are UTF-8; anything else is VB_NONE.
 *
 * TOTP, in and out, is the JSON the vault stores (serde's form), UTF-8:
 *   {"secret":s,"issuer":s,"account":s,"digits":u8,"period":u32,
 *    "algorithm":"Sha1"|"Sha256"|"Sha512"[,"piece":u8][,"alone":true]
 *    [,"fixed":true]}
 * Written in this order without white space, "piece" only when not 0,
 * "alone" and "fixed" only when true. Read as serde_json reads it: any
 * order, "algorithm" and what follows it optional, unknown members
 * skipped, a member given twice refused, an array of the values taken.
 *
 * Integers in results are little-endian.
 */
#ifndef VB_TOTP_H
#define VB_TOTP_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Totp::code_at. Result: u8 1, u32 seconds remaining, u32 length, the
 * code (UTF-8). */
int32_t vb_totp_code_at(const uint8_t *totp, size_t totp_len, uint64_t unix_seconds,
                        uint8_t *out, size_t out_cap);

/* parse_otpauth: TEXT in, TOTP out. */
int32_t vb_totp_parse_otpauth(const uint8_t *uri, size_t uri_len, uint8_t *out, size_t out_cap);

/* Totp::from_secret: three TEXTs in, TOTP out. */
int32_t vb_totp_from_secret(const uint8_t *secret, size_t secret_len, const uint8_t *issuer,
                            size_t issuer_len, const uint8_t *account, size_t account_len,
                            uint8_t *out, size_t out_cap);

/* Totp::fixed_value: TEXT in, TOTP out. */
int32_t vb_totp_fixed_value(const uint8_t *value, size_t value_len, uint8_t *out, size_t out_cap);

/* Totp::owner_marker: TOTP out. */
int32_t vb_totp_owner_marker(uint8_t *out, size_t out_cap);

/* Totp::is_owner_marker: TOTP in; one byte out, 0 or 1. */
int32_t vb_totp_is_owner_marker(const uint8_t *totp, size_t totp_len, uint8_t *out,
                                size_t out_cap);

/* Totp::piece_for: TOTP out. `x` past 255 or a key that is not 32 bytes
 * is VB_NONE. */
int32_t vb_totp_piece_for(const uint8_t *totp, size_t totp_len, uint64_t x, const uint8_t *key,
                          size_t key_len, uint8_t *out, size_t out_cap);

/* Totp::join: two TOTPs in, TOTP out. */
int32_t vb_totp_join(const uint8_t *a, size_t a_len, const uint8_t *b, size_t b_len, uint8_t *out,
                     size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
