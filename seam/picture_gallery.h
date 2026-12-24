/* The seam for vulti-core's picture/hidden/gallery.rs (the generated
 * pictures) and picture/hidden/attack.rs (the damage a hidden key must
 * survive): module `picture_gallery`, on top of the base (picture.h).
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-picture_gallery/src/seam_c.rs, over a copy of the Rust files,
 * which are private in vulti-core) and the Blood port
 * (blood/picture_gallery/seam.blood).
 *
 * Results: the bytes written (at least 1), VB_NONE for invalid input, or
 * VB_TOO_SMALL (`out_cap` too small, nothing written). VB_NONE wins over
 * VB_TOO_SMALL. 0 is a trap. An exact fit succeeds. The size of a result
 * is checked before the work, so asking with a small buffer is cheap.
 *
 * Layouts. Integers are little-endian u32; a float is the u32 of its bits,
 * and results are to be compared as bits.
 *   IMAGE   u32 w, u32 h, then w*h f32, row by row
 *   RGBA    4*w*h bytes, row by row
 *   TEXT    u32 length, then the UTF-8 bytes
 * A slice that is an IMAGE is exactly that long. An f32 scalar is its bits
 * in the low half of a uint64_t, the high half 0.
 *
 * Limits, on both sides (outside them the call is VB_NONE). An IMAGE: each
 * side at most 16384, w*h at most 2^26, in and out. A generated picture:
 * w and h at least 1 (*) and at most 8192, w*h at most 2^24 (the scenes
 * hold scratch images up to 22 times the picture's size). Where the Rust
 * panics the seam says VB_NONE first, on both sides; those are marked (*).
 */
#ifndef VB_PICTURE_GALLERY_H
#define VB_PICTURE_GALLERY_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* STYLES.len(), VARIANTS, GALLERY: three u32. */
int32_t vb_picture_gallery_info(uint8_t *out, size_t out_cap);

/* style_of: a u32, the style's place in STYLES. Any index. */
int32_t vb_picture_gallery_style_of(uint64_t index, uint8_t *out,
                                    size_t out_cap);

/* variant_of: a u32. Any index. */
int32_t vb_picture_gallery_variant_of(uint64_t index, uint8_t *out,
                                      size_t out_cap);

/* name_of: TEXT. Any index. */
int32_t vb_picture_gallery_name_of(uint64_t index, uint8_t *out,
                                   size_t out_cap);

/* Style::name: TEXT. `style` is a place in STYLES. */
int32_t vb_picture_gallery_style_name(uint64_t style, uint8_t *out,
                                      size_t out_cap);

/* gallery: RGBA. `index` under 2^32 (the Rust adds it to a seed; the sum
 * overflows only near 2^64). */
int32_t vb_picture_gallery_gallery(uint64_t index, uint64_t w, uint64_t h,
                                   uint8_t *out, size_t out_cap);

/* render: RGBA. `style` is a place in STYLES; any variant, any seed. */
int32_t vb_picture_gallery_render(uint64_t style, uint64_t variant,
                                  uint64_t seed, uint64_t w, uint64_t h,
                                  uint8_t *out, size_t out_cap);

/* attack::jpeg: IMAGE. `q` is a u32 (taken as 1..100). */
int32_t vb_picture_gallery_jpeg(const uint8_t *img, size_t img_len, uint64_t q,
                                uint8_t *out, size_t out_cap);

/* attack::noise: IMAGE. */
int32_t vb_picture_gallery_noise(const uint8_t *img, size_t img_len,
                                 uint64_t sigma, uint64_t seed, uint8_t *out,
                                 size_t out_cap);

/* attack::quantize: IMAGE. */
int32_t vb_picture_gallery_quantize(const uint8_t *img, size_t img_len,
                                    uint8_t *out, size_t out_cap);

/* attack::shrink: IMAGE. `longest` (the Rust's `long`) at most 16384.
 * (*) an image under 2 wide or high. */
int32_t vb_picture_gallery_shrink(const uint8_t *img, size_t img_len,
                                  uint64_t longest, uint8_t *out,
                                  size_t out_cap);

/* attack::screenshot: IMAGE, 1170 x 2532. (*) an image under 2 wide or
 * high; one so wide that its height comes to 0 at 1170 wide. */
int32_t vb_picture_gallery_screenshot(const uint8_t *img, size_t img_len,
                                      uint8_t *out, size_t out_cap);

/* attack::print_photo: IMAGE, floor(1.5 span) x floor(1.2 span). `printer`
 * 0 inkjet, 1 laser; `span` 1 (*) to 8192; `tilt` -1 to 1 (past it the
 * horizon can come into the frame (*)); any `rot_deg`, any seed. The image
 * at least 2 wide and high (*), each side at most 8192, w*h at most 2^24. */
int32_t vb_picture_gallery_print_photo(const uint8_t *img, size_t img_len,
                                       uint64_t printer, uint64_t span,
                                       uint64_t tilt, uint64_t rot_deg,
                                       uint64_t seed, uint8_t *out,
                                       size_t out_cap);

/* attack::suite: the name of damage `index` (0 to 7): TEXT. */
int32_t vb_picture_gallery_suite_name(uint64_t index, uint8_t *out,
                                      size_t out_cap);

/* attack::suite: damage `index` done to an image: IMAGE. The limits of
 * print_photo and screenshot for the image, whatever the index. */
int32_t vb_picture_gallery_suite(const uint8_t *img, size_t img_len,
                                 uint64_t index, uint8_t *out, size_t out_cap);

/* The arithmetic under the pictures, for a sweep: function `which` of each
 * (x, y), two lists of f32 equally long (1 to 2^20). Writes a u64 for
 * each: an f32's or f64's bits, any NaN as the usual one of its type.
 *   0 cos  1 sin  2 ln  3 powf  4 hypot  5 powi (y's bits, at most 64)
 *   6 rem_euclid  7 %  8 round  9 floor  10 fract  11 max  12 min
 *   13 total_cmp (0 less, 1 equal, 2 greater)  14 signum
 *   15, 16 the f64 sine and cosine of x degrees, taken together
 *   17, 18 the sine and the cosine of x, taken together (one call to the C
 *   library, with other results than 0 and 1)
 * 6: VB_NONE when a y is 0. */
int32_t vb_picture_gallery_math(const uint8_t *xs, size_t xs_len,
                                const uint8_t *ys, size_t ys_len,
                                uint64_t which, uint8_t *out, size_t out_cap);

#endif
