# picture_gallery

`picture/hidden/gallery.rs` (the generated pictures) and
`picture/hidden/attack.rs` (the damage a hidden key must survive) of
vulti-core at 336499a3f89d4d6bc3a84789e0e01a0dee2b19cf, ported from the
Rust. The seam is `seam/picture_gallery.h`; the comparison is
`harness-picture_gallery`.

| File | What |
|---|---|
| `gallery.blood` | gallery.rs, namespace `picture.gallery` |
| `attack.blood` | attack.rs, namespace `picture.attack` |
| `libmf.blood` | the C library's functions beyond the base's `picture.Libm`, and `powi` |
| `seam.blood` | the C exports |
| `base/` | copies of files of `blood/picture`, not to be edited |

## The copies in base/

A Blood package can depend on another by path only inside a workspace, and
`blood/` is not one ("dependency 'picture' at '../picture' does not resolve
to a workspace member"). So the four files this needs are copied, unchanged,
from `blood/picture` as committed. Their git blobs (`git hash-object`):

| File | Blob |
|---|---|
| `base/rng.blood` | c3e962a8b9653f32455ddc475a093519826ea7b9 |
| `base/libm.blood` | ba3eda76e8cf93fa504e2e4e1d1e98d4cb985567 |
| `base/par.blood` | 8d8ac20118e57c33c9cb0b46d5010d9a08ac5058 |
| `base/image.blood` | 938ecaebb2925efd1a1af88bcb9a025d3f7e9bc2 |

At the merge `base/` goes and `blood/picture`'s own files take its place.

## The sine and the cosine

Where the Rust takes both of one angle, its optimised build on Apple's
systems makes one call, `__sincosf_stret`, and that rounds differently from
`sinf` and `cosf` for 590,438,462 of the 2^32 f32 values. The pictures show
it, so the port makes the same call wherever the optimised Rust does
(`cos_sin` in gallery.blood, `sincos` in attack.blood). An unoptimised Rust
build makes the two calls and draws 16 of 192 pictures tried differently, so
the comparison is with the release build only.

## Where the shape differs from the Rust

- `suite` returns names with a `Damage`, an enum with an `apply`, where the
  Rust returns boxed closures: Blood cannot store a closure.
- `print_photo` is in three functions, so that full-size steps are freed
  as soon as they are used.
- The `leaf` closure of the scenes is a struct, `Leaf`, with a method.
- `Rgbf` is written out, `[f32; 3]`: Blood has no plain type alias.
- `Draw` is the services the scenes need: tasks, `Libm` and `Libmf`.
