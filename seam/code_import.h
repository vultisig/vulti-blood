/*
 * The C seam of `code_import`: what both the Rust reference
 * (harness/code_import) and the Blood library (target/blood/libvb_code_import)
 * export. See PORTING.md, "The seam", for the rules every seam keeps.
 *
 * Inputs and results hold one-time code secrets. Neither side logs them, and
 * each wipes what it makes of them; `out` and the inputs are the caller's to
 * wipe.
 *
 * Framing: integers little-endian; `str` is a u32 length then UTF-8; `list X`
 * is a u32 count then the items; `opt str` is a u8 (0 none, 1 some) then, for
 * 1, the str.
 *
 *   totp    = str secret (from an import: upper-case base32, whole, with no
 *             padding or white space),
 *             str issuer, str account, u8 digits, u32 period, u8 algorithm (0 SHA-1, 1 SHA-256, 2 SHA-512), u8 piece,
 *             u8 alone, u8 fixed
 *   skipped = str issuer, str account,
 *             u8 reason (0 Counter, 1 OtherKind, 2 Unreadable)
 *   codes   = u8 status; for status 0 then:
 *             u32 batch_index, u32 batch_size, u32 batch_id,
 *             u32 missing_parts, list totp, list skipped
 *   status  = 0 read, 1 Error::NotCodeExport, 2 Error::EncryptedCodeExport,
 *             3 Error::FileTooLarge
 */
#ifndef VB_CODE_IMPORT_SEAM_H
#define VB_CODE_IMPORT_SEAM_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/*
 * code_import::parse_migration: one Google Authenticator transfer code.
 * `uri` is the link's text; not UTF-8: VB_NONE (the Rust takes a &str).
 * Writes `codes`.
 */
int32_t vb_code_import_migration(const uint8_t *uri, size_t uri_len,
                                 uint8_t *out, size_t out_cap);

/*
 * code_import::parse_export: the bytes of an authenticator app's export.
 * Any bytes are valid input. Writes `codes`.
 */
int32_t vb_code_import_export(const uint8_t *data, size_t data_len,
                              uint8_t *out, size_t out_cap);

/*
 * code_import::plan: where each code goes among the vault's entries.
 *
 * `entries`: a JSON array of vault entries in their serde form, as the core
 *   itself wrote them: trusted, so a caller must not pass an entry serde
 *   would refuse. The port reads id, host, username, deleted, file, item and
 *   totp (all but alone) and does not check the other fields.
 * `roots`: list opt str, one for each entry: sites::site_of_login(host);
 *   then list opt str, one for each code: sites::normalize_host(issuer).
 *   None where there is none. They are two rules: a stored host loses every
 *   dot at its end ("bank.com.." is bank.com), an issuer one, so that
 *   "bank.com.." is no site. PASSED IN, not ported: both need the Public
 *   Suffix List. The caller gives the issuer's root for every code;
 *   whether the issuer is a site at all is decided inside.
 * `codes`: list totp.
 *
 * VB_NONE: entries are not such JSON, a frame is malformed or has bytes left
 * over, or the counts of roots are not those of entries and codes.
 * Writes a list with one placement for each code:
 *   u8 0 Attach, str id  |  u8 1 AlreadyThere, str id
 *   u8 2 NewLogin, str site  |  u8 3 Place, list str ids
 */
int32_t vb_code_import_plan(const uint8_t *entries, size_t entries_len,
                            const uint8_t *roots, size_t roots_len,
                            const uint8_t *codes, size_t codes_len,
                            uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif
