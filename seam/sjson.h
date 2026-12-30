/* The seam of blood/sjson, the JSON reader the other Blood modules have
 * copies of. For harness/sjson alone, which compares it with serde_json; no
 * app calls it. The rules are PORTING.md's, "The seam".
 *
 * Integers are little-endian; `text` is a u32 length, then UTF-8.
 */
#ifndef VB_SJSON_H
#define VB_SJSON_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* serde_json::from_slice::<Value>. VB_NONE where that is an error. A value:
 *   u8 0 null | u8 1 true | u8 2 false
 *   u8 3 number: u8 1 when it is a u64, else 0; the u64 (else 0); its f64 bits
 *   u8 4, text
 *   u8 5 array: u32 count, the values
 *   u8 6 object: u32 count, then text and value for each member as they are
 *        written, a name given twice too */
int32_t vb_sjson_value(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);

/* serde_json::from_slice of harness/sjson's `Shape`, a struct with a member
 * of each sort the modules read. VB_NONE where that is an error. Writes:
 *   text a; u64 b; u8 1 and list of text c, or u8 0;
 *   list of (text, text) d, by name; u8 1 and text e.a, u8 e.n, or u8 0;
 *   u8 f */
int32_t vb_sjson_shape(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);

/* The same from text, serde_json::from_str: VB_NONE, too, where a byte
 * anywhere is no UTF-8. */
int32_t vb_sjson_shape_text(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);

/* vb_sjson_value, _shape and _shape_text without their checks of the reader
 * against itself, for the benchmark. */
int32_t vb_sjson_shape_once(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);
int32_t vb_sjson_shape_text_once(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);
int32_t vb_sjson_value_once(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);

/* Doc.parse and Doc.parse_text alone, for the benchmark: one byte, 1, or
 * VB_NONE. */
int32_t vb_sjson_parse(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);
int32_t vb_sjson_parse_text(const uint8_t *json, size_t json_len, uint8_t *out, size_t out_cap);

#endif
