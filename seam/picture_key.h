/* The seam for the picture key of vulti-core (module `picture::hidden`):
 * picture/hidden/{embed,read,mod}.rs, over the base of seam/picture.h.
 *
 * Both sides export exactly these symbols: the Rust reference
 * (harness-picture_key/src/seam_c.rs, over a copy of the Rust files, which
 * are private in vulti-core) and the Blood port
 * (blood/picture_key/seam.blood).
 *
 * THE KEY IS SECRET. Results of embed, read, read_gray, find, key_of,
 * format, tile, soft and decode hold it or give it away: never log them.
 *
 * Results: the bytes written (at least 1), VB_NONE for invalid input, or
 * VB_TOO_SMALL (`out_cap` too small, nothing written). VB_NONE wins over
 * VB_TOO_SMALL. 0 is a trap. An exact fit succeeds. Where the size of a
 * result follows from the inputs it is checked before the work. "Nothing
 * found" is a result (a tag of 0), not VB_NONE.
 *
 * Layouts. Integers are little-endian; a float is its bits, and results are
 * to be compared as bits.
 *   IMAGE    u32 w, u32 h, then w*h f32, row by row; here every value must
 *            be finite and at most 16 in size, and w and h at least 2
 *   PARAMS   u32 cells, f32 cell_px, f32 pilot (12 bytes): cells one of 8,
 *            16, 32, 64, 128; cell_px 1 to 64; pilot 0 to 1
 *   LATTICE  f32 a.x, a.y, b.x, b.y (16 bytes), finite
 *   AFFINE   f32 o.x, o.y, u.x, u.y, v.x, v.y (24 bytes): the image pixel of
 *            cell (0, 0), and one cell's step along each axis
 *   HOMOG    f64 h[8], cu, cv, su, cx, cy, sx (112 bytes)
 *   WEIGHTS  i64 u0, v0, step, cols, rows, then cols*rows f32
 *   READING  16 bytes of key, f32 snr, f32 cell_px (24 bytes)
 * An f32 scalar is its bits in the low half of a uint64_t, the high half 0.
 *
 * Limits, on both sides (outside them the call is VB_NONE): the sizes of
 * seam/picture.h. A wrong length is an answer of find and hide ("nothing");
 * of read, embed and the others it is VB_NONE.
 */
#ifndef VB_PICTURE_KEY_H
#define VB_PICTURE_KEY_H

#include <stddef.h>
#include <stdint.h>

#define VB_NONE (-1)
#define VB_TOO_SMALL (-2)

/* ---- The module's public functions. ---- */

/* embed_scrambled (embed is scramble 0). `rgba`: 4*w*h bytes; `key`: 16
 * bytes; `params`: PARAMS; `strength`: f32 floor, gain, ceil, contrast,
 * mottle, each finite and at most 4 in size; `scramble` 0 to 3. Writes
 * 4*w*h bytes of RGBA. */
int32_t vb_picture_key_embed(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                             uint64_t h, const uint8_t *key, size_t key_len,
                             const uint8_t *params, size_t params_len,
                             const uint8_t *strength, size_t strength_len,
                             uint64_t scramble, uint8_t *out, size_t out_cap);

/* read. Writes u32 1 and a READING, or u32 0: also for a shape
 * no tile of `cells` can be read from (for 32, under 103 on the short side
 * when the long one is brought to 2048), at once. */
int32_t vb_picture_key_read(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                            uint64_t h, const uint8_t *params,
                            size_t params_len, uint8_t *out, size_t out_cap);

/* read_gray of an IMAGE. As read. */
int32_t vb_picture_key_read_gray(const uint8_t *img, size_t img_len,
                                 const uint8_t *params, size_t params_len,
                                 uint8_t *out, size_t out_cap);

/* find. Any rgba_len. Writes u32 1 and the 16 bytes of key, or u32 0. As
 * read. */
int32_t vb_picture_key_find(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                            uint64_t h, uint8_t *out, size_t out_cap);

/* ---- Format helpers. ---- */

/* to_side: `rgba` (4*w*h bytes, w and h at least 2) with its long side
 * brought to 2048. Writes u32 w, u32 h, and the RGBA. */
int32_t vb_picture_key_to_side(const uint8_t *rgba, size_t rgba_len,
                               uint64_t w, uint64_t h, uint8_t *out,
                               size_t out_cap);

/* message_bits (160 bytes, 0 or 1), then coded_of (498 bytes). */
int32_t vb_picture_key_format(const uint8_t *key, size_t key_len,
                              uint64_t scramble, uint8_t *out, size_t out_cap);

/* key_of. `bits`: 160 bytes, each 0 or 1. As find. */
int32_t vb_picture_key_key_of(const uint8_t *bits, size_t bits_len,
                              uint8_t *out, size_t out_cap);

/* Layout::new for `cells`: each cell's sign (f32), then each cell's bit
 * (u16), then each cell's pilot (f32). */
int32_t vb_picture_key_layout(uint64_t cells, uint8_t *out, size_t out_cap);

/* Layout::tile of a key's coded bits: cells*cells f32. */
int32_t vb_picture_key_tile(const uint8_t *key, size_t key_len,
                            uint64_t scramble, const uint8_t *params,
                            size_t params_len, uint8_t *out, size_t out_cap);

/* The constants: u32 KEY, CODED, SCRAMBLES, SIDE, f32 MARGIN, the PARAMS
 * DEFAULT, then BOOST (8 times the five f32 of `strength`). */
int32_t vb_picture_key_constants(uint8_t *out, size_t out_cap);

/* ---- Stages of reading, in order. `img` is the picture as read: an IMAGE
 * with its long side at most 2048 (what read_gray resizes to). ---- */

/* autocorrelation and peaks, in find_lattice. The long side at most 1024.
 * Writes u32 0 (too small for the tile), or u32 1, f32 rmin, rmax, tau, u32
 * count and for each peak f32 height, x, y, then u32 side and side*side f32.
 * `out` must hold 1024 + 4*(m+9)^2 bytes, m the shorter side, whatever the
 * result's size. */
int32_t vb_picture_key_autocorr(const uint8_t *img, size_t img_len,
                                uint64_t cells, uint8_t *out, size_t out_cap);

/* lattices. Writes u32 count and the LATTICEs, in the order found. */
int32_t vb_picture_key_lattices(const uint8_t *img, size_t img_len,
                                uint64_t cells, uint8_t *out, size_t out_cap);

/* orientations: the ways round a tile may lie that are tried, at most 3, best
 * first. The lattice must be one cell_of takes: a cell of 1 to 64 pixels, no
 * edge longer than the picture; VB_NONE also when folding it is more work than
 * WORK_LIMIT. Writes f32 cell size, u32 count, and for each f32 z, u.x, u.y,
 * v.x, v.y, d.x, d.y. */
int32_t vb_picture_key_orient(const uint8_t *img, size_t img_len,
                              uint64_t cells, const uint8_t *lattice,
                              size_t lattice_len, uint8_t *out,
                              size_t out_cap);

/* grow, on the image whitened for a cell of `cp` (an f32 scalar, 1 to 64)
 * pixels, from the AFFINE `start` over the range that covers the image with
 * a pad of 2; `t` 1 or 2. The affine: finite, o at most 1e5 in size and the
 * steps at most 256, a cell of at least 0.25 square pixels, a range of at
 * most 2^24 cells. Writes u32 0, or u32 1, a HOMOG and WEIGHTS. */
int32_t vb_picture_key_grow(const uint8_t *img, size_t img_len, uint64_t cells,
                            const uint8_t *start, size_t start_len,
                            uint64_t cp, uint64_t t, uint8_t *out,
                            size_t out_cap);

/* The soft bits, in decode, before a scramble is undone: on the map grow
 * gives for `t` 1 or 2 (with its weights if `weighted` is 1), or on `start`
 * itself for `t` 0 (weighted 0). Writes u32 0 (grow found no map), or u32 1,
 * f32 off.x, off.y, and 498 f32. */
int32_t vb_picture_key_soft(const uint8_t *img, size_t img_len, uint64_t cells,
                            const uint8_t *start, size_t start_len,
                            uint64_t cp, uint64_t t, uint64_t weighted,
                            uint8_t *out, size_t out_cap);

/* decode on the same. Writes u32 0 (no map), u32 1 (no key there), or u32 2
 * and a READING. */
int32_t vb_picture_key_decode(const uint8_t *img, size_t img_len,
                              uint64_t cells, const uint8_t *start,
                              size_t start_len, uint64_t cp, uint64_t t,
                              uint64_t weighted, uint8_t *out, size_t out_cap);

/* ---- The pieces of the stages. ---- */

/* fold_at. `map`: an AFFINE (as in grow) or a HOMOG (finite, su not 0);
 * `range`: i64 u0, u1, v0, v1, at most 2^20 cells, each at most 2^20 in size;
 * `off`: f32 x, y, at most 64 in size; `weights`: empty, or WEIGHTS (step,
 * cols, rows at least 1). Writes cells*cells f32. */
int32_t vb_picture_key_fold(const uint8_t *img, size_t img_len, uint64_t cells,
                            const uint8_t *map, size_t map_len,
                            const uint8_t *range, size_t range_len,
                            const uint8_t *off, size_t off_len,
                            const uint8_t *weights, size_t weights_len,
                            uint8_t *out, size_t out_cap);

/* locate, of two lists of cells*cells finite f32 at most 1e6 in size;
 * `window` 0 to 64, or 2^32 for none. Writes u32 0, or u32 1, f32 d.x, d.y,
 * z. */
int32_t vb_picture_key_locate(const uint8_t *f, size_t f_len,
                              const uint8_t *pilot, size_t pilot_len,
                              uint64_t cells, uint64_t window, uint8_t *out,
                              size_t out_cap);

/* equalize, of the same. Writes cells*cells f32. */
int32_t vb_picture_key_equalize(const uint8_t *f, size_t f_len,
                                const uint8_t *pilot, size_t pilot_len,
                                uint64_t cells, uint8_t *out, size_t out_cap);

/* Homog::fit. `points`: at least one, at most 2^16, each f32 cell x, y,
 * image x, y, weight, all finite and at most 1e6 in size; `tol` an f32
 * scalar; `probes`: pairs of f32. Writes u32 0, or u32 1, the HOMOG, and at
 * each probe Homog::at (f32 x, y). */
int32_t vb_picture_key_homog(const uint8_t *points, size_t points_len,
                             uint64_t tol, const uint8_t *probes,
                             size_t probes_len, uint8_t *out, size_t out_cap);

/* range_of. `affine`: finite, at most 1e6 in size; pad at most 16. A
 * map with no area gives the ends of an i64. Writes i64 u0, u1, v0, v1. */
int32_t vb_picture_key_range(const uint8_t *affine, size_t affine_len,
                             uint64_t w, uint64_t h, uint64_t pad,
                             uint8_t *out, size_t out_cap);

/* One arithmetic function over a list, to compare it on many inputs. `xs`:
 * u64s (at least one, at most 2^22), each an argument's bits (f32 bits in the
 * low half; for a function of two, the second f32 in the high half; for 13,
 * pairs of u64). Writes a u64 for each. `f`: 0 round, 1 floor, 2 ceil, 3 sqrt,
 * 4 to i64, 5 to u64, 6 to u8 (all of an f32), 7 i64 to f32, 8 f64 to f32, 9
 * sqrt of an f64, 10 min, 11 max, 12 total_cmp (0, 1, 2 for less, equal,
 * greater) of two f32, 13 max of two f64, 14 exp of an f32, 15 cos, 16 sin of
 * an f64. A NaN result is written as the usual one, 0x7fc00000 or
 * 0x7ff8000000000000. */
int32_t vb_picture_key_math(uint64_t f, const uint8_t *xs, size_t xs_len,
                            uint8_t *out, size_t out_cap);

/* hide, with every damage of attack.rs's suite: seconds. Any
 * rgba_len. Writes u32 1, u32 step, u32 width, u32 height and the RGBA at that
 * size (long side 2048), or u32 0 when nothing survives, the shape is
 * not one can_hold takes, or rgba is not 4*w*h bytes. */
int32_t vb_picture_key_hide(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                            uint64_t h, const uint8_t *key, size_t key_len,
                            uint8_t *out, size_t out_cap);

/* embed_checked, w and h at least 64 (a limit of this seam). `margin`: the
 * bits of an f32. Writes u32 1, u32 step, f32 worst and the RGBA, or u32 0. */
int32_t vb_picture_key_embed_checked(const uint8_t *rgba, size_t rgba_len,
                                     uint64_t w, uint64_t h,
                                     const uint8_t *key, size_t key_len,
                                     const uint8_t *params, size_t params_len,
                                     uint64_t margin, uint8_t *out,
                                     size_t out_cap);

/* How hide chooses with the free reader and with the one told where each
 * damage leaves the tile, side by side (harness-picture_key/tests/told.rs).
 * Blood only. Writes u32 the try the free one chose, u32 the told one
 * (0xffffffff: none), then for each damage looked at u32 try, u32 damage, f32
 * strength free, f32 told (all ones: not asked). */
int32_t vb_picture_key_told(const uint8_t *rgba, size_t rgba_len, uint64_t w,
                            uint64_t h, const uint8_t *key, size_t key_len,
                            uint8_t *out, size_t out_cap);

#endif
