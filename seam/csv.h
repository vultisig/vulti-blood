/* The seam for vulti-core's `csv` module.
 *
 * Both sides export exactly this symbol: the Rust reference
 * (harness-csv/src/seam_c.rs) and the Blood port (blood/csv). Framing,
 * results and traps are as PORTING.md says ("The seam").
 *
 * The output holds every password in plain text: that is what the
 * operation is for. Callers must not log it, nor the input.
 *
 * `entries`: a list of vault entries.
 *   u32 LE            count
 *   count times:
 *     u32 LE          length of the document in bytes
 *     bytes           one `Entry` as Vulti stores it: a JSON object, the
 *                     serde form of vulti-core's vault::Entry
 * Bytes left over after the last entry make the input invalid.
 *
 * Result: the CSV text, UTF-8, no byte-order mark:
 *   "Title,URL,Username,Password,Notes,OTPAuth\r\n", then one line ending
 *   in "\r\n" for each entry that is a login, in the order given. Never
 *   empty, so there is no tag byte.
 *   VB_NONE when the framing is wrong, or a document is not JSON, or one of
 *   the fields read has the wrong type or is missing (host, username,
 *   password and notes are required; so are totp's secret, issuer, account,
 *   digits and period when there is a totp).
 *   VB_TOO_SMALL when `out_cap` is less than the text; nothing is written.
 *
 * Where the two sides differ, on input Vulti never writes: the fields the
 * CSV does not read (id, quick, updated_at, what is inside file, item and
 * passkey, totp's piece, ...) are checked by the Rust (serde) and not by
 * the Blood, which also takes a member written twice (the last counts)
 * where serde refuses it. Serde in turn takes a struct written as an array
 * and an algorithm written as {"Sha1":null}, and unread values nested more
 * than 127 deep, bytes that are not UTF-8 and lone \u surrogates inside
 * members it does not know; the Blood gives VB_NONE for those.
 */
#ifndef VB_CSV_H
#define VB_CSV_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* csv::logins_csv. */
int32_t vb_csv_logins_csv(const uint8_t *entries, size_t entries_len,
                          uint8_t *out, size_t out_cap);

#endif
