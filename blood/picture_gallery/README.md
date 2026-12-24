# picture_gallery

`picture/hidden/gallery.rs` (the generated pictures) and
`picture/hidden/attack.rs` (the damage a hidden key must survive) of
vulti-core at b373506d43521263cec6e7f9e4013fa96e070d77 (Vulti branch
`harden-picture_gallery`), ported from the Rust. What was wrong before that
and what the rule is now is in HARDENING.md. The seam is `seam/picture_gallery.h`; the comparison is
`harness-picture_gallery`.

| File | What |
|---|---|
| `gallery.blood` | gallery.rs, namespace `picture.gallery` |
| `attack.blood` | attack.rs, namespace `picture.attack` |
| `libmf.blood` | the C library's functions beyond the base's `picture.Libm` |
| `seam.blood` | the C exports |
| `base/` | copies of files of `blood/picture`, not to be edited |

## The copies in base/

A Blood package can depend on another by path only inside a workspace, and
`blood/` is not one ("dependency 'picture' at '../picture' does not resolve
to a workspace member"). So the four files this needs are copied, unchanged,
from `blood/picture` as committed in 39642ca. Their git blobs (`git hash-object`):

| File | Blob |
|---|---|
| `base/rng.blood` | a9c5b2f2364499cfd3b37b79e1e8f7aacfd70841 |
| `base/libm.blood` | ba3eda76e8cf93fa504e2e4e1d1e98d4cb985567 |
| `base/par.blood` | 40965931cb87016019b88e156b86d94bc502963b |
| `base/image.blood` | 0be1042903d6a678ba010fd94b6482a95c4a77cb |

At the merge `base/` goes and `blood/picture`'s own files take its place.

## The sine and the cosine

The gallery's functions (`sin`, `cos`, `pow`, `exp` in gallery.blood, the
Rust's `Steady`) are the C library's f64 ones, rounded to f32, so that the
pictures do not hang on the build or, but for about one call in 2^28, on
the system. `powi` multiplies in a fixed order. The attacks keep the f32
functions: their pictures are looked at and thrown away.

## Where the shape differs from the Rust

- `suite` returns names with a `Damage`, an enum with an `apply`, where the
  Rust returns boxed closures: Blood cannot store a closure.
- `print_photo` is in three functions, so that full-size steps are freed
  as soon as they are used.
- The `leaf` closure of the scenes is a struct, `Leaf`, with a method.
- `Rgbf` is written out, `[f32; 3]`: Blood has no plain type alias.
- `Draw` is the services the scenes need: tasks, `Libm` and `Libmf`.
