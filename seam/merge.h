/* The seam of `merge` (vulti-core's merge.rs, SPEC.md 6.34): field-by-field
 * merge of an entry's versions. Exported by the Rust reference
 * (harness/merge) and by the Blood library (target/blood/libvb_merge.dylib).
 * See PORTING.md, "The seam", for the rules every function here keeps.
 *
 * Returns: the bytes written (at least 1); -1 (VB_NONE) invalid input;
 * -2 (VB_TOO_SMALL) `out` is too small, nothing written; 0 a trap.
 *
 * ENTRY    An entry as the JSON Vulti stores it in: its serde form, UTF-8
 *          (blood/merge/ENTRY.md). In: whatever
 *          `serde_json::from_str::<Entry>` takes; anything else is VB_NONE.
 *          Out: exactly what `serde_json::to_string(&entry)` writes. A
 *          member Entry does not have is dropped, as Vulti drops it.
 * ENTRIES  u32 count, then per entry: u32 length, ENTRY.
 * DOMAINS  u32 count, then per name: u32 length, the name; u32 length, its
 *          registrable domain. (Integers are little-endian.)
 *
 * Entries hold secrets: nothing here logs or keeps them. What a function
 * reads and makes it wipes; the caller wipes the buffers it passed.
 * The caller dates what `versions` and `combine` give (merge.rs `after`).
 */
#ifndef VB_MERGE_H
#define VB_MERGE_H

#include <stddef.h>
#include <stdint.h>

/* No function of merge.rs: an entry read and written back (ENTRY -> ENTRY). */
int32_t vb_merge_entry(const uint8_t *entry, size_t entry_len,
                       uint8_t *out, size_t out_cap);

/* stamp(entry, field): when the field last changed. Out: u64. `field` is
 * UTF-8; one that is no field's name gives the entry's `updated_at`, unless
 * the entry's stamps have it. */
int32_t vb_merge_stamp(const uint8_t *entry, size_t entry_len,
                       const uint8_t *field, size_t field_len,
                       uint8_t *out, size_t out_cap);

/* compact(entry). Out: ENTRY. */
int32_t vb_merge_compact(const uint8_t *entry, size_t entry_len,
                         uint8_t *out, size_t out_cap);

/* normal(entry). Out: ENTRY. (The Blood library alone; the reference is
 * called directly.) */
int32_t vb_merge_normal(const uint8_t *entry, size_t entry_len,
                        uint8_t *out, size_t out_cap);

/* stamped(entry, previous). `previous` with length 0 is none. Out: ENTRY. */
int32_t vb_merge_stamped(const uint8_t *entry, size_t entry_len,
                         const uint8_t *previous, size_t previous_len,
                         uint8_t *out, size_t out_cap);

/* merge_versions(newest, others). `versions`: ENTRIES, the newest first and
 * at least that one (else VB_NONE). Out: a byte 0 when there is nothing to
 * merge (Rust's None), or a byte 1 then the merged ENTRY. */
int32_t vb_merge_versions(const uint8_t *versions, size_t versions_len,
                          uint8_t *out, size_t out_cap);

/* combine(logins). `logins`: ENTRIES, at least one (else VB_NONE, Rust's
 * None). Out: ENTRY.
 * `domains`: DOMAINS, what the public suffix list says (the list is not
 * ported). It must have every `host` and alternate host of the logins that
 * is a valid name and neither an IP address nor a name of several labels
 * whose last is a number, spelled without white space around it or dots at
 * the end and in lower case, with its registrable domain (the name itself
 * when it has none); what `normalize_host` gives for it is as good. The
 * reference reads the frame and then asks its own list; the Blood library
 * gives VB_NONE when it needs a name that is not there. */
int32_t vb_merge_combine(const uint8_t *logins, size_t logins_len,
                         const uint8_t *domains, size_t domains_len,
                         uint8_t *out, size_t out_cap);

#endif
