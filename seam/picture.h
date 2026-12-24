/* The seam for the base of vulti-core's hidden picture key (module
 * `picture`): picture/mod.rs (the generator) and picture/hidden/
 * {image,fft,conv,par}.rs.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-picture/src/seam_c.rs, over a copy of the Rust files, which are
 * private in vulti-core) and the Blood port (blood/picture/seam.blood).
 *
 * Results: the bytes written (at least 1), VB_NONE for invalid input, or
 * VB_TOO_SMALL (`out_cap` too small, nothing written). VB_NONE wins over
 * VB_TOO_SMALL. 0 is a trap. An exact fit succeeds. The size of a result
 * is known from the inputs and is checked before the work, so asking with
 * a small buffer is cheap.
 *
 * Layouts. Integers are little-endian u32; a float is the u32 of its bits,
 * and results are to be compared as bits.
 *   IMAGE   u32 w, u32 h, then w*h f32, row by row
 *   CARRAY  u32 w, u32 h, then w*h pairs (f32 re, f32 im), row by row
 *   BYTES   u32 length, then the bytes
 * A slice that is an IMAGE or a CARRAY is exactly that long. A list of f32
 * is a multiple of 4 bytes long. An f32 scalar is its bits in the low half
 * of a uint64_t, the high half 0.
 *
 * Limits, on both sides (outside them the call is VB_NONE): every width
 * and height that goes in or comes out at most 16384, and width*height at
 * most 2^26. They are the seam's own. A picture asked for past the
 * module's largest (2^29 pixels, image::MAX_PIXELS) is not refused: it is
 * made empty, 0 x 0, as in the Rust. Nothing the seam lets in makes either
 * side panic or trap.
 */
#ifndef VB_PICTURE_H
#define VB_PICTURE_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* Rng: one generator from `seed`; `count` (1..2^20) rounds of next (u64),
 * f (f32), range(a, b) (f32), below(n) (u64), chance(p) (u32 0 or 1), in
 * that order, 28 bytes a round. below(0) is 0. */
int32_t vb_picture_rng(uint64_t seed, uint64_t count, uint64_t a, uint64_t b,
                       uint64_t n, uint64_t p, uint8_t *out, size_t out_cap);

/* Gray::from_rgba. `rgba` may be shorter or longer than 4*w*h: pixels it
 * lacks are 0. Writes an IMAGE. */
int32_t vb_picture_from_rgba(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                             uint64_t h, uint8_t *out, size_t out_cap);

/* Gray::to_rgba of an IMAGE. Writes BYTES. */
int32_t vb_picture_to_rgba(const uint8_t *img, size_t img_len, uint8_t *out,
                           size_t out_cap);

/* Gray::sample and Gray::sample_clamped at each point. `points`: pairs of
 * f32 (x, y), at least one. Writes for each: u32 1 and sample's f32, or
 * u32 0 and 0; then sample_clamped's f32. 12 bytes a point.
 * Any image, empty too, and any x and y, infinity and NaN too. */
int32_t vb_picture_sample(const uint8_t *img, size_t img_len,
                          const uint8_t *points, size_t points_len,
                          uint8_t *out, size_t out_cap);

/* Gray::blur. Writes an IMAGE. Any image and any sigma: over 16384 it is
 * 16384, and NaN makes every pixel NaN. */
int32_t vb_picture_blur(const uint8_t *img, size_t img_len, uint64_t sigma,
                        uint8_t *out, size_t out_cap);

/* Gray::resize. Writes an IMAGE. Any image (an empty one gives zeros), and
 * a new width or height of 0. */
int32_t vb_picture_resize(const uint8_t *img, size_t img_len, uint64_t nw,
                          uint64_t nh, uint8_t *out, size_t out_cap);

/* Gray::noise. Writes an IMAGE. Any scale, NaN included. */
int32_t vb_picture_noise(uint64_t w, uint64_t h, uint64_t scale, uint64_t seed,
                         uint8_t *out, size_t out_cap);

/* Gray::fbm. Writes an IMAGE. Any scale; octaves below 2^32,
 * those past the 32nd left out. */
int32_t vb_picture_fbm(uint64_t w, uint64_t h, uint64_t scale,
                       uint64_t octaves, uint64_t seed, uint8_t *out,
                       size_t out_cap);

/* Gray::crop. Writes an IMAGE: the part of the w x h pixels from (x0, y0)
 * that is inside the image, so a smaller one where they reach past its
 * edges. With w or h 0, the empty w x h asked for (within the limits). */
int32_t vb_picture_crop(const uint8_t *img, size_t img_len, uint64_t x0,
                        uint64_t y0, uint64_t w, uint64_t h, uint8_t *out,
                        size_t out_cap);

/* Gray::whiten (also what exercises map and zip). Writes an IMAGE,
 * its values all within -3..3 (never NaN). Any image, sigma and smooth. */
int32_t vb_picture_whiten(const uint8_t *img, size_t img_len, uint64_t sigma,
                          uint64_t smooth, uint8_t *out, size_t out_cap);

/* fft2 of a CARRAY; `inverse` 0 or 1. Writes a CARRAY.
 * With a width or height not a power of two, `a` as it is. */
int32_t vb_picture_fft2(const uint8_t *a, size_t a_len, uint64_t inverse,
                        uint8_t *out, size_t out_cap);

/* fft2_part. `rows`: h bytes, 0 for a row to skip; `cols`: w bytes, 0 for
 * a column not wanted. Writes a CARRAY. Sizes as in fft2. */
int32_t vb_picture_fft2_part(const uint8_t *a, size_t a_len, uint64_t inverse,
                             const uint8_t *rows, size_t rows_len,
                             const uint8_t *cols, size_t cols_len,
                             uint8_t *out, size_t out_cap);

/* xcorr of two lists of n*n f32. Writes as many f32 as `f` has (at least
 * one, each list at most 2^26): zeros when n is not a power of two or a
 * list is shorter than n*n. */
int32_t vb_picture_xcorr(const uint8_t *f, size_t f_len, const uint8_t *g,
                         size_t g_len, uint64_t n, uint8_t *out,
                         size_t out_cap);

/* conv::encode. `bits`: one byte each; at most 2^24. Writes BYTES. */
int32_t vb_picture_conv_encode(const uint8_t *bits, size_t bits_len,
                               uint8_t *out, size_t out_cap);

/* conv::decode. `soft`: a list of f32, at most 2^24. Writes BYTES. */
int32_t vb_picture_conv_decode(const uint8_t *soft, size_t soft_len,
                               uint8_t *out, size_t out_cap);

/* par::map: for each u32 of `items` (at least one, at most 2^20), the
 * first output of an Rng seeded with it (u64). */
int32_t vb_picture_par_map(const uint8_t *items, size_t items_len,
                           uint8_t *out, size_t out_cap);

#endif
