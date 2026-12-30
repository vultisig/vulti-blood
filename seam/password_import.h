/* The seam for the import of logins from another password manager: what
 * vulti-core's password_import.rs does. The Blood port (blood/password_import)
 * exports exactly these symbols; harness/password_import compares it with the
 * Rust, called directly.
 *
 * What the Rust asks of its other modules is asked of the caller, so an
 * import is:
 *   1. read(file)      the rows, or why the file is refused
 *   2. ask(rows)       for each row its site and its one-time-code lines;
 *                      the caller asks the core (site_of_login;
 *                      parse_otpauth or Totp::from_secret)
 *   3. plan(rows, answers, vault, now, random)   the new logins and the counts
 * and, when the user says Import, not_in(vault now, those logins). An app
 * exchange starts at 2 with rows of its own. The caller adds what a new entry
 * has besides: the code's own object, and the login page
 * (normalize_login_url(page, host)).
 *
 * Buffers are the caller's; nothing is allocated across the boundary and
 * no pointer is kept after a call returns. Everything here holds
 * passwords: nothing is printed or logged.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       an input that is not framed as below
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the call trapped (blood_last_trap_code())
 *
 * Integers are little-endian. TEXT: u32 length, then UTF-8. MAYBE: u8 0,
 * or u8 1 and a TEXT. A list: u32 count, then the items.
 *
 * ROWS    a list of: TEXT title, url, username, password, notes, otp
 * LOGINS  a list of: TEXT host; MAYBE site_of_login(host); TEXT username,
 *         password, notes; TEXT the one-time code's secret, empty without
 *         one: as Totp::from_secret(secret) keeps it, or as it stands where
 *         that does not read it. Of a vault: its entries without the files
 *         and the deleted ones.
 */
#ifndef VB_PASSWORD_IMPORT_H
#define VB_PASSWORD_IMPORT_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* The file's bytes in. Result: u8 1 and ROWS, or one byte: 2 not a text
 * CSV, 3 no URL, Username or Password column, 4 nothing in it, 5 larger
 * than 32 MiB. */
int32_t vb_password_import_read(const uint8_t *data, size_t data_len, uint8_t *out, size_t out_cap);

/* ROWS in. Result, a list with an item for each row: TEXT site (the
 * host its address names; empty: none); a list of u8 1 (an otpauth URI: ask
 * parse_otpauth) or 0 (a setup key: ask Totp::from_secret, with the row's
 * title as sites::trim leaves it, and its username), TEXT line. */
int32_t vb_password_import_ask(const uint8_t *rows, size_t rows_len, uint8_t *out, size_t out_cap);

/* ROWS, the core's answers, the vault's LOGINS, the date added and random
 * bytes in: 16 for each row, or VB_NONE. The first new login's id is made of
 * the first 16, and so on; no byte may be used for another call's logins.
 * Answers, a list with an item for each row: MAYBE site_of_login(site); a list with an
 * item for each line asked about, MAYBE its secret, 0 where it does not
 * read. Result: u8 1, or 4 when nothing is new, known or repeated (for a
 * CSV: there are no logins in it); u32 already in the vault, u32 empty
 * rows, u32 repeated in the file, u8 1 when not one row of
 * the file has a password (of an app exchange the Rust does not say it), else
 * 0; a list of the new logins: u32 its row, TEXT host, username, password,
 * notes; u8 quick; u32 which of the row's lines is its code, 0xFFFFFFFF for
 * none; TEXT page, the address its login page is read from (empty: none);
 * TEXT id; u64 added, u64 changed. */
int32_t vb_password_import_plan(const uint8_t *rows, size_t rows_len, const uint8_t *answers,
                                size_t answers_len, const uint8_t *existing, size_t existing_len,
                                uint64_t now, const uint8_t *random, size_t random_len,
                                uint8_t *out, size_t out_cap);

/* The vault's LOGINS and new LOGINS in. Result: a list of u32, which of
 * the new ones the vault does not have. */
int32_t vb_password_import_not_in(const uint8_t *existing, size_t existing_len,
                                  const uint8_t *entries, size_t entries_len, uint8_t *out,
                                  size_t out_cap);

/* A login as the + form makes it (new_login). In: the site as typed, UTF-8;
 * MAYBE site_of_login of what `ask` says is the site of a row with that url
 * alone; the username, UTF-8; the date added; 16 random bytes. Result: TEXT
 * id, TEXT host, TEXT username, u64 added, u64 changed. All else of the login
 * is as the user gave it. */
int32_t vb_password_import_new_login(const uint8_t *site, size_t site_len, const uint8_t *root,
                                     size_t root_len, const uint8_t *username, size_t username_len,
                                     uint64_t now, const uint8_t *random, size_t random_len,
                                     uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
