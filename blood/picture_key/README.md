# blood/picture_key

The hidden picture key itself: ports of `picture/hidden/{embed,read,mod}.rs`
(namespaces `picture.embed`, `picture.read`, `picture.hidden`), on the base
layer of `blood/picture`. Compared bit for bit with the Rust, at every stage
of a read (`harness-picture_key/`, `seam/picture_key.h`).

## base/

Files of `blood/picture`, copied and never edited here: a package can depend
on another by path only through a `workspace.blood` in a folder above both,
which this repo does not have. When there is one, delete `base/` and add the
dependency; the merge can check nothing changed with `git hash-object`:

| File | Git blob (as in commit 39642ca) |
|---|---|
| `base/rng.blood` | `fb91df98eb749ad12e78bdd3778ae03057b05401` |
| `base/libm.blood` | `ba3eda76e8cf93fa504e2e4e1d1e98d4cb985567` |
| `base/image.blood` | `d52c56dbb0e00f2331fc68b8f249a2f0e8b28187` |
| `base/fft.blood` | `d3e8a8bac01499261dc040915c9d09541df9110c` |
| `base/conv.blood` | `4ad57a52691a545409350d73995aa027fdb19ad3` |
| `base/par.blood` | `2786b23926c3810ca628059a58e07f331bb0a8a9` |

They are the hardened base (`blood/picture/HARDENING.md`), as is the Rust
this is compared with (3f6bfc16).

## gallery/

Files of `blood/picture_gallery`, copied the same way, for the damages `hide`
tries (`gallery.blood` only because `attack.blood` uses its `total_cmp`):

| File | Git blob (as in commit f0544a3) |
|---|---|
| `gallery/attack.blood` | `219ea5e729c1af67325700f3a4e392edd2d44d28` |
| `gallery/gallery.blood` | `e432822f4595dbfb7b4d7c20c0f1219f4a99d20c` |
| `gallery/libmf.blood` | `89ccf8993948b8e2b02854f3cd884e21247171e9` |

`embed.blood`, `read.blood` and `mod.blood` use only the public signatures
of `blood/picture/README.md`.

## Where the shape differs from the Rust

- **`hide` and `embed_checked` are in two parts**: the loop, which takes the
  damages from its caller (`hide_with`, `embed_checked_with`), so that a test
  can count its tries, and the function of the Rust, which gives it
  `picture.attack.suite()`.
- **Two functions of read.rs are cut in two**, so that the seam can show
  what passes between the halves: `find_lattice` (`autocorrelation`,
  `peaks_of`), `decode` (`soft_bits`).
- **`hide` tells its reader where the tile lies** (`told.blood`, not of the
  Rust): it made the damage, so it knows. What lies there is tried first, and
  with no key there the strength is given up; with one, the free reader's walk
  is made over in its order and its budget, what is known not done twice. So a
  strength is taken only if the free reader takes it, with the same number. It
  could be refused where the free reader takes it, if the lattice that gives
  the key lies more than 0.2 of a tile off: then the next, stronger one is
  tried. `harness-picture_key/tests/told.rs` reads both ways and lists any.
  The picture is read once more as it is given, by `find`; the Rust gives it
  after the damages alone.
- **`hide` keeps what no strength changes**: what drawing takes from the
  picture alone (`picture.embed.Ground`) and the paper of the print asked
  first (`picture.attack.far_paper`). The Rust makes them each time.
- **The budget** is what is left of it, passed `mut`, and a step that would
  overspend fails with `Spent`; the Rust has a struct and an outer `None`.
- **`V` is a struct** (`x`, `y`) where the Rust has `[f32; 2]`, and `Map` is
  `Warp` (`Map` is Blood's dictionary). `Homog` and `Warp` are not `Copy`.
- **Closures kept in a variable** (`at`, `score`, `sub`, `solve`) are
  functions here, and the autocorrelation with its limits is a struct
  (`Lags`): a Blood closure is only ever an argument.
- **`VULTI_DEBUG`**, which the Rust has in its tests only, is left out.
- **`to_side`** resizes one channel at a time where the Rust holds all four.

## Secrets

`message_bits`, `coded_of`, the tile, the soft bits, the decoded bits and
`Reading` are the key or give it away, and the module wipes its own.
`Reading` is a linear struct: whoever is given one must `wipe` it. The
caller wipes the key it gives `hide`, the key `find` gives it, and both
pictures. The large arrays that worked on a marked picture, which is the key
too, are wiped before they are given back (`tests/given_back.rs`; the Rust
leaves them). Left behind: copies on stacks, which Blood cannot wipe
(`harness-picture_key/tests/wipe.rs` counts both), and rows of a marked
picture in small arrays of the blur and the transforms.

A key that `find` gives is what the picture says, checked for errors with an
unkeyed 32-bit check that anyone can make pass. It proves nothing until the
vault's sealed share opens with it (docs/SPEC.md in Vulti). `HARDENING.md`
has the rules for sizes and the work budget.

## The Rust it is compared with

The release build of the pin, on this Mac. Rust's debug build can round
differently (it does not merge the sine and the cosine of an angle into one
call). These three files take neither; `Plan::new` of the base does, and its
values, kept as f32, are the same both ways for every plan up to 2^20 points
(`sincos_makes_the_same_plans_as_cos_and_sin`).
