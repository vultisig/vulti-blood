/* The seam for the apps' list model: what the vault's main list shows
 * (Kotlin: engine/ListModel.kt; Swift: Shared/Core/EntryList.swift). There
 * is no Rust reference. The behaviour is the rule defined in
 * blood/list_model/DIFFERENCES.md, which says where each app departs from it.
 *
 * Buffers are the caller's; nothing is allocated across the boundary and no
 * pointer is kept after a call returns. Every function takes two frames:
 * VAULT, the entries, and ASK, the question. Entries come back as their
 * positions in VAULT (u32), never as ids or text.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       a frame that does not read, or text that is not UTF-8
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the call trapped (blood_last_trap_code())
 *
 * Integers are little-endian. TEXT: u32 length, UTF-8 bytes. LIST of x:
 * u32 count, then each x. IDX: u32, a position in VAULT. BOOL: u8 0 or 1.
 * An answer starts with u8 1. Times are any one unit, bigger is later.
 *
 * No password or code crosses the seam, only whether there is one. What the
 * core knows of a site or an item is passed in (normalizeHost, itemTitle,
 * itemSearchText, itemKinds), so the caller also chooses a title's language.
 * Dates as text, and every word of the interface, are the caller's: nothing
 * here reads a clock, a time zone or a locale.
 *
 * VAULT: LIST of
 *   u8 flags     1 has a password, 2 has a one-time code, 4 deleted,
 *                8 has a second factor kept elsewhere, 16 a file, 32 an item
 *   u64 created, u64 updated, u64 retired (0: not)
 *   TEXT id, host, root (normalizeHost(host); "" if it refuses),
 *        username, notes, label
 *   with 8:  TEXT method, detail
 *   with 16: TEXT label, name, folder
 *   with 32: TEXT kind, group (its ItemKind's group, else the kind), title
 *            (as typed), shown (itemTitle), folder, search (itemSearchText)
 * USED: LIST of TEXT id, u64 when. An id at most once.
 */
#ifndef VB_LIST_MODEL_H
#define VB_LIST_MODEL_H

#include <stddef.h>
#include <stdint.h>

#ifndef VB_NONE
#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* The list.
 * ASK: TEXT query; u8 sort (0 Name, 1 Newest, 2 Recently changed, 3 Label,
 *   4 Username, 5 Retired); u8 filter (0 Passwords, 1 Files, 2 2FA, 3 Cards,
 *   4 IDs, 5 Wi-Fi, 6 Notes, 7 Secret keys, 8 All); u8 factor and TEXT key,
 *   used with filter 2 (0 any, 1 Vulti code, 2 the address `key`, 3 the
 *   number with the digits `key`, 4 another way, 5 none); BOOL only, LIST of
 *   TEXT ids (the pill's own set, when `only`); USED.
 * Result: u8 1;
 *   LIST of IDX           the rows, in order
 *   u8 grouped            0 no, 1 by label, 2 by username; then LIST of
 *                         TEXT key, TEXT heading ("": No label or No
 *                         username), LIST of IDX
 *   LIST of IDX           Recent, at most 5
 *   LIST of IDX           the rows with Recent first
 *   BOOL long             letter sections apply; then LIST of
 *                         u8 letter ('#' or 'A'-'Z'), LIST of rows:
 *                         u8 0, IDX  or  u8 1, TEXT site, LIST of IDX
 *   u32                   how many rows the sections hold
 *   LIST of u8            the sorts to offer
 *   LIST of u8            the filters to offer
 *   BOOL                  offer the filter at all
 *   LIST of               2FA by kind: u8 factor, TEXT key, TEXT shown */
int32_t vb_list_model_view(const uint8_t *vault, size_t vault_len, const uint8_t *ask, size_t ask_len,
                           uint8_t *out, size_t out_cap);

/* A site page: its live logins. ASK: TEXT host, TEXT root, USED.
 * Result: u8 1, LIST of IDX. */
int32_t vb_list_model_site(const uint8_t *vault, size_t vault_len, const uint8_t *ask, size_t ask_len,
                           uint8_t *out, size_t out_cap);

/* The file explorer.
 * ASK: TEXT folder (the one open), TEXT query, LIST of TEXT extra (empty
 *   folders this device keeps); TEXT from, TEXT to (a rename or move);
 *   TEXT parent, TEXT name (a new folder's), BOOL and TEXT same (the folder
 *   being renamed, which may keep its name).
 * Result: u8 1; LIST of TEXT every folder, by its bytes; LIST of TEXT the
 *   folders right in `folder`; LIST of IDX the files and notes in it; u32
 *   how many at any depth; LIST of IDX the search's; LIST of TEXT where a
 *   file may move to; LIST of IDX, TEXT the entries `from`-to-`to` changes
 *   and their new folder; BOOL and TEXT the new folder's path, if it may be. */
int32_t vb_list_model_files(const uint8_t *vault, size_t vault_len, const uint8_t *ask, size_t ask_len,
                            uint8_t *out, size_t out_cap);

/* Recently used. ASK: USED; TEXT id, u64 when (one opened); USED other.
 * Result: u8 1; USED with it opened, the newest 20, by id; USED and other
 *   together, the newest 20, by id; LIST of IDX VAULT, last used first. */
int32_t vb_list_model_used(const uint8_t *vault, size_t vault_len, const uint8_t *ask, size_t ask_len,
                           uint8_t *out, size_t out_cap);

/* A row's small texts. VAULT is read but not used. ASK: TEXT title, TEXT
 * file name, u64 file size, TEXT the language's decimal mark ("."). Result:
 * u8 1; u8 the title's letter; TEXT the file's type ("PDF"; "FILE" when it
 * has none, for the caller to put into words); TEXT its size ("1.2 MB"); TEXT the title's
 * key (what texts are compared by); TEXT the title trimmed. */
int32_t vb_list_model_text(const uint8_t *vault, size_t vault_len, const uint8_t *ask, size_t ask_len,
                           uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif
#endif
