/* The seam for vulti-core's `genpass` module: generated passwords and
 * the wording of their strength. Rules common to every seam: PORTING.md.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness/genpass/src/lib.rs) and the Blood port (blood/genpass).
 *
 * Return value: the bytes written to `out`, VB_NONE or VB_TOO_SMALL
 * (nothing written). VB_NONE wins over VB_TOO_SMALL.
 *
 * A style is three scalars: `words` 0..=255 (a u8 in Rust), `digits` and
 * `special` 0 or 1. Any other value returns VB_NONE.
 *
 * Integers in results are little-endian; an f64 is its bits as a u64.
 */
#ifndef VB_GENPASS_H
#define VB_GENPASS_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* Room for the longest password there is. */
#define VB_GENPASS_LONGEST 84

/* genpass::generate_password. `random` stands in for the system's random
 * source, so that the two sides can be compared: every draw takes its next four bytes as a little-endian u32.
 * A password takes one draw a word, one for the digits, one for the
 * special character, in that order, and a draw is repeated while it is
 * refused (which value a draw gives is fixed: x < 2^32 - 2^32 mod n, or
 * n less where n divides 2^32, gives x mod n; about one in two million for a word, one in 15 million for the
 * digits, one in 500 million for the special character).
 *
 * Writes: u32 bytes of `random` used, then the password (ASCII, to the
 * end of the result). THE RESULT IS A SECRET: the caller wipes `out` and
 * `random`.
 *
 * VB_NONE: `words` outside 2..=10, or `random` ran out. The caller must
 * not try again with the same bytes, nor use any byte twice. */
int32_t vb_genpass_generate_password(uint64_t words, uint64_t digits,
                                     uint64_t special,
                                     const uint8_t *random, size_t random_len,
                                     uint8_t *out, size_t out_cap);

/* genpass::generate_password from the system's own random source: the one
 * to use for real. Writes: the password (ASCII). THE RESULT IS A SECRET:
 * the caller wipes `out`; everything else is wiped inside.
 *
 * VB_NONE: `words` outside 2..=10, or the system gave no random bytes.
 * VB_TOO_SMALL: `out_cap` under VB_GENPASS_LONGEST, whatever the style: a
 * caller that asked again until a password fitted would favour the short
 * words. No random bytes are taken then. */
int32_t vb_genpass_generate_password_system(uint64_t words, uint64_t digits,
                                            uint64_t special,
                                            uint8_t *out, size_t out_cap);

/* genpass::password_bits. Writes: u32. Any `words` 0..=255. */
int32_t vb_genpass_password_bits(uint64_t words, uint64_t digits,
                                 uint64_t special,
                                 uint8_t *out, size_t out_cap);

/* genpass::crack_times. Writes: f64 careless_secs, f64 proper_secs
 * (infinite for many words). Any `words` 0..=255. */
int32_t vb_genpass_crack_times(uint64_t words, uint64_t digits,
                               uint64_t special,
                               uint8_t *out, size_t out_cap);

/* genpass::human_duration of the f64 with the bits `secs_bits`, any bits
 * at all. Writes: the text. */
int32_t vb_genpass_human_duration(uint64_t secs_bits,
                                  uint8_t *out, size_t out_cap);

/* genpass::strength_line. Writes: the text. Any `words` 0..=255. */
int32_t vb_genpass_strength_line(uint64_t words, uint64_t digits,
                                 uint64_t special,
                                 uint8_t *out, size_t out_cap);

#endif
