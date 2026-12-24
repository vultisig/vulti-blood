/* The seam for vulti-core's `csv` module.
 *
 * Both sides export exactly these symbols: the Rust reference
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
 * `vb_csv_logins_csv` gives the CSV text, UTF-8, no byte-order mark:
 *   "Title,URL,Username,Password,Notes,OTPAuth\r\n", then one line ending
 *   in "\r\n" for each entry that is a login, in the order given. A field
 *   with text in it is in quotes, quotes doubled; an empty one is empty.
 *   Never empty, so there is no tag byte.
 * `vb_csv_export_logins` gives four counts, then the same text:
 *   u32 LE          logins in the text
 *   u32 LE          one-time codes left out: they make no code on their own
 *   u32 LE          passkeys left out
 *   u32 LE          logins with a NUL in a field, written as U+FFFD
 *   bytes           the text, to the end
 *
 * Both:
 *   VB_NONE when the framing is wrong, or a document is not one that
 *   serde_json::from_str::<Entry> takes: UTF-8, every field of the type (not
 *   only those the CSV reads) there or defaulted and of its type, none
 *   twice, unknown ones passed over.
 *   VB_TOO_SMALL when `out_cap` is less than the result; nothing is written.
 *
 * Secrets: the callee wipes what it allocates. The caller wipes `entries`,
 * `out` (also after VB_TOO_SMALL and VB_NONE: nothing was written, but it
 * may be an old buffer) and every copy it makes of either.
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

/* csv::export_logins. */
int32_t vb_csv_export_logins(const uint8_t *entries, size_t entries_len,
                             uint8_t *out, size_t out_cap);

#endif
