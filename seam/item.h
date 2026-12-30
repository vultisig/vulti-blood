/* The seam of vulti-core's item.rs: typed items (cards, IDs, Wi-Fi
 * networks, notes, secret keys, SSH keys).
 *
 * Both sides export these: the Blood library built from blood/item and the
 * Rust reference in harness/item. Conventions: PORTING.md, "The seam".
 *
 * Every function returns the number of bytes written to `out` (at least 1),
 * -1 for no result (an input that does not parse, or the operation's own
 * "none"), or -2 when `out` is too small (nothing written). 0 is only ever
 * a Blood trap.
 *
 * Inputs
 *   item    an `Item` in the JSON the vault stores it in (serde's form):
 *           {"kind":..,"title":..,"fields":{..},"folder":..}. Not UTF-8, or
 *           refused by serde: -1.
 *   others  UTF-8 text unless said otherwise; not UTF-8: -1.
 *
 * Outputs ("u32" is little-endian)
 *   str     u32 length, then that many bytes of UTF-8. Used where the text
 *           may be empty.
 *   list    u32 count, then the items.
 *   text    UTF-8 bytes, no length: never empty.
 *   json    an `Item` as serde_json writes it.
 *
 * Inputs may hold card numbers, passwords and keys: neither side prints or
 * keeps them.
 */
#ifndef VB_ITEM_H
#define VB_ITEM_H

#include <stddef.h>
#include <stdint.h>

/* kinds(): the whole table, in menu order. A list of kinds, each
 *   str kind, str name, str plural, str group, u8 titled, list of str types,
 *   list of fields, each
 *     str key, str label, str hint, u8 secret, u8 multiline, u8 date,
 *     list of str choices */
int32_t vb_item_kinds(uint8_t *out, size_t out_cap);

/* The module's constants: str CARD, IDENTITY, WIFI, NOTE, SSH, SECRET,
 * PHOTOS; list of str SECRET_TYPES; list of str CARD_NETWORKS;
 * u32 CARD_DIGITS. */
int32_t vb_item_constants(uint8_t *out, size_t out_cap);

/* kind(): one kind, laid out as in vb_item_kinds. -1: not known. */
int32_t vb_item_kind(const uint8_t *kind, size_t kind_len, uint8_t *out, size_t out_cap);

/* card_network(): text. -1: none. */
int32_t vb_item_card_network(const uint8_t *number, size_t number_len, uint8_t *out, size_t out_cap);

/* serde_json::from_str::<Item>, then serde_json::to_string: json. */
int32_t vb_item_json(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);

/* Item::field(): str, empty when the item has no such field. */
int32_t vb_item_field(const uint8_t *item, size_t item_len, const uint8_t *key, size_t key_len,
                      uint8_t *out, size_t out_cap);

/* Item::photos(): list of str. */
int32_t vb_item_photos(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);

/* Item::with_photos(): json. `ids` is a list of str, and nothing after it
 * (malformed: -1). */
int32_t vb_item_with_photos(const uint8_t *item, size_t item_len, const uint8_t *ids, size_t ids_len,
                            uint8_t *out, size_t out_cap);

/* Item::id_name(), photo_label(), display_title(), auto_title(),
 * search_text(): str. */
int32_t vb_item_id_name(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);
int32_t vb_item_photo_label(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);
int32_t vb_item_display_title(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);
int32_t vb_item_auto_title(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);
int32_t vb_item_search_text(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);

/* Item::wifi_qr(): text. -1: not a Wi-Fi item, or one with no name. */
int32_t vb_item_wifi_qr(const uint8_t *item, size_t item_len, uint8_t *out, size_t out_cap);

/* Item::from_wifi_qr(): json. -1: not a join-network code, or no name. */
int32_t vb_item_from_wifi_qr(const uint8_t *text, size_t text_len, uint8_t *out, size_t out_cap);

#endif
