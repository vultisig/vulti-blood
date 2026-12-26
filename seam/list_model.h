/* The seam for the vault's list and its files: what vulti-core's
 * list_model.rs answers, one function for each question vulti-ffi's
 * EntryIndex takes and each of its functions without an index. The Blood port
 * (blood/list_model) exports exactly these symbols; harness-list_model
 * compares it with the Rust, called directly.
 *
 * There is no index: the list's rows come with each question. Rows come back
 * as their positions in LIST (u32), never as ids or text.
 *
 * Buffers are the caller's; nothing is allocated across the boundary and no
 * pointer is kept after a call returns.
 *
 * Return value: the number of bytes written to `out` (at least 1), or
 *   VB_NONE       a frame that does not read, or text that is not UTF-8
 *   VB_TOO_SMALL  `out_cap` is too small; nothing was written
 *   0             the call trapped (blood_last_trap_code())
 *
 * Integers are little-endian. TEXT: u32 length, UTF-8 bytes. LIST of x:
 * u32 count, then each x. IDX: u32, a position in LIST. BOOL: u8 0 or 1.
 * An input that is a text alone is its UTF-8. Times are any one unit, bigger is
 * later.
 *
 * No password, code or secret field crosses the seam, and no login's notes. What
 * the core knows of an entry is passed in (list_model::Rows::of). Dates as
 * text, and every word of the interface, are the caller's.
 *
 * LIST: LIST of ROW, one for each entry, in their order; LIST of TEXT english,
 *       TEXT shown: what the app shows for the English word that names an item
 *       without a title ("Card"), where that is another word.
 * ROW:
 *   u8 flags     1 has a password, 2 has a one-time code, 4 deleted,
 *                8 has a second factor kept elsewhere, 16 a file, 32 an item,
 *                64 a passkey's own entry shown with its login
 *   u64 created, u64 updated, u64 retired (0: not)
 *   TEXT id, host, root (sites::site_of_login(host); "" for none),
 *        username, label
 *   with 8:  TEXT method, detail
 *   with 16: TEXT label, name, folder
 *   with 32: TEXT group (item::kind's, else the kind), BOOL a note, TEXT title
 *            (as typed), TEXT shown (Item::display_title), BOOL word (there is
 *            no title, and `shown` is its kind's name or one of its types), TEXT
 *            folder, TEXT text (Item::search_text), TEXT notes
 *   with 64: IDX the login's (passkey::folds)
 * USED: LIST of TEXT id, u64 when: entries opened on this device.
 * ONLY: u8 0, or u8 1 and LIST of IDX: a segment's own set (`pick`), in which a
 *       retired login is listed by its kind like any other.
 * FACTOR: u8 0 a code Vulti holds; 1, TEXT the address, folded; 2, TEXT the
 *       number's digits; 3 another way; 4 no second factor.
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

/* EntryIndex::view, what a screen shows.
 * ask: TEXT query; u8 sort (0 Name, 1 Newest, 2 Changed, 3 Label, 4 Username,
 *   5 Retired); u8 kind (0 Passwords, 1 Files, 2 Codes, 3 Cards, 4 Ids, 5 Wifi,
 *   6 Notes, 7 Secrets, 8 All); u8 0 or u8 1 and FACTOR, used with kind 2; u8
 *   pill (0 none, 1 All, 2 Shared, 3 Decoy); USED.
 * Result: LIST of IDX the rows, in order; LIST of IDX those opened last, at most
 *   5; BOOL long; LIST of u8 letter ('#' or 'A'-'Z'), u32 how many lines; LIST
 *   of IDX the long list's lines; LIST of u32 its line, TEXT the site, LIST of
 *   IDX its logins; LIST of TEXT key, TEXT name, u32 how many rows: the
 *   headings; LIST of u32, for each kind how many it would show; LIST of BOOL,
 *   whether there is any of each; BOOL there is more than one kind to choose
 *   from; u8 the kind shown; BOOL there is a retired login. */
int32_t vb_list_model_view(const uint8_t *list, size_t list_len, const uint8_t *ask, size_t ask_len,
                           const uint8_t *only, size_t only_len, uint8_t *out, size_t out_cap);

/* EntryIndex::factors. only: ONLY. Result: LIST of FACTOR, TEXT shown, u32 how
 * many. */
int32_t vb_list_model_factors(const uint8_t *list, size_t list_len, const uint8_t *only,
                              size_t only_len, uint8_t *out, size_t out_cap);

/* EntryIndex::site, a site's page. host and root (site_of_login(host), empty for
 * none): UTF-8; used: USED. Result: LIST of IDX. */
int32_t vb_list_model_site(const uint8_t *list, size_t list_len, const uint8_t *host, size_t host_len,
                           const uint8_t *root, size_t root_len, const uint8_t *used, size_t used_len,
                           uint8_t *out, size_t out_cap);

/* EntryIndex::pick, the entries with these ids. ids: LIST of TEXT. Result: LIST
 * of IDX, for ONLY. */
int32_t vb_list_model_pick(const uint8_t *list, size_t list_len, const uint8_t *ids, size_t ids_len,
                           uint8_t *out, size_t out_cap);

/* EntryIndex::passkeys. Result: LIST of IDX the passkey's, IDX its login's. */
int32_t vb_list_model_passkeys(const uint8_t *list, size_t list_len, uint8_t *out, size_t out_cap);

/* EntryIndex::folders. extra: LIST of TEXT. Result: LIST of TEXT. */
int32_t vb_list_model_folders(const uint8_t *list, size_t list_len, const uint8_t *extra,
                              size_t extra_len, uint8_t *out, size_t out_cap);

/* EntryIndex::files_in. folder: UTF-8. Result: LIST of IDX. */
int32_t vb_list_model_files_in(const uint8_t *list, size_t list_len, const uint8_t *folder,
                               size_t folder_len, uint8_t *out, size_t out_cap);

/* EntryIndex::count_in. folder: UTF-8. Result: u32. */
int32_t vb_list_model_count_in(const uint8_t *list, size_t list_len, const uint8_t *folder,
                               size_t folder_len, uint8_t *out, size_t out_cap);

/* EntryIndex::files_found. query: UTF-8. Result: LIST of IDX. */
int32_t vb_list_model_files_found(const uint8_t *list, size_t list_len, const uint8_t *query,
                                  size_t query_len, uint8_t *out, size_t out_cap);

/* EntryIndex::moved. from, to: UTF-8. Result: LIST of IDX, TEXT its new folder. */
int32_t vb_list_model_moved(const uint8_t *list, size_t list_len, const uint8_t *from,
                            size_t from_len, const uint8_t *to, size_t to_len, uint8_t *out,
                            size_t out_cap);

/* folders_in_order. paths: LIST of TEXT. Result: LIST of TEXT. */
int32_t vb_list_model_folders_in_order(const uint8_t *paths, size_t paths_len, uint8_t *out,
                                       size_t out_cap);

/* folders_inside. folder: UTF-8; paths: LIST of TEXT. Result: LIST of TEXT. */
int32_t vb_list_model_folders_inside(const uint8_t *folder, size_t folder_len, const uint8_t *paths,
                                     size_t paths_len, uint8_t *out, size_t out_cap);

/* folder_moved. All UTF-8. Result: TEXT. */
int32_t vb_list_model_folder_moved(const uint8_t *path, size_t path_len, const uint8_t *from,
                                   size_t from_len, const uint8_t *to, size_t to_len, uint8_t *out,
                                   size_t out_cap);

/* folder_named. parent, name: UTF-8; taken: LIST of TEXT; same: UTF-8, empty for
 * none (no folder is ever named so). Result: u8 0, or u8 1 and TEXT. */
int32_t vb_list_model_folder_named(const uint8_t *parent, size_t parent_len, const uint8_t *name,
                                   size_t name_len, const uint8_t *taken, size_t taken_len,
                                   const uint8_t *same, size_t same_len, uint8_t *out,
                                   size_t out_cap);

/* file_type. name: UTF-8. Result: TEXT, empty without one (an app says "FILE"). */
int32_t vb_list_model_file_type(const uint8_t *name, size_t name_len, uint8_t *out, size_t out_cap);

/* file_size. point: UTF-8, the language's decimal mark. Result: TEXT. */
int32_t vb_list_model_file_size(uint64_t bytes, const uint8_t *point, size_t point_len, uint8_t *out,
                                size_t out_cap);

/* title_letter. title: UTF-8. Result: u8 '#' or 'A'-'Z'. */
int32_t vb_list_model_title_letter(const uint8_t *title, size_t title_len, uint8_t *out,
                                   size_t out_cap);

/* The record of what was opened, which the apps keep: the core has no part in
 * it. ids: LIST of TEXT, the entries'. ask: USED; TEXT id, u64 when (one
 * opened); USED other. An id at most once in a USED here.
 * Result: USED with it opened, the newest 20, by id; USED and other together,
 *   the newest 20, by id; LIST of u32, the places of `ids`, last used first. */
int32_t vb_list_model_used(const uint8_t *ids, size_t ids_len, const uint8_t *ask, size_t ask_len,
                           uint8_t *out, size_t out_cap);

#ifdef __cplusplus
}
#endif
#endif
