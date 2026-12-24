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

| File | Git blob (as in commit 54983ae) |
|---|---|
| `base/rng.blood` | `c3e962a8b9653f32455ddc475a093519826ea7b9` |
| `base/libm.blood` | `ba3eda76e8cf93fa504e2e4e1d1e98d4cb985567` |
| `base/image.blood` | `938ecaebb2925efd1a1af88bcb9a025d3f7e9bc2` |
| `base/fft.blood` | `be684d8879f6003a615a5b60c21d390ec88f42fe` |
| `base/conv.blood` | `9d067683bb73be4e60d73451b4ca7d0445359678` |
| `base/par.blood` | `8d8ac20118e57c33c9cb0b46d5010d9a08ac5058` |

They are the version before the base was hardened (39642ca), because the pin
this is compared with (336499a) is too.

## gallery/

Files of `blood/picture_gallery`, copied the same way, for the damages `hide`
tries (`gallery.blood` only because `attack.blood` uses its `total_cmp`):

| File | Git blob (as in commit 29f414e) |
|---|---|
| `gallery/attack.blood` | `e1031f9abe524fd20f2986f378e00dd47892466b` |
| `gallery/gallery.blood` | `aade06e958dd3e5980a1da48a32fd5d2068e03e2` |
| `gallery/libmf.blood` | `51d072d613055f6d97fa0091e9983ece3726b9f4` |

`embed.blood`, `read.blood` and `mod.blood` use only the public signatures
of `blood/picture/README.md`.

## Where the shape differs from the Rust

- **`hide` and `embed_checked` are in two parts**: the loop, which takes the
  damages from its caller (`hide_with`, `embed_checked_with`), so that a test
  can count its tries, and the function of the Rust, which gives it
  `picture.attack.suite()`.
- **Three functions of read.rs are cut in two**, so that the seam can show
  what passes between the halves: `find_lattice` (`autocorrelation`,
  `peaks_of`), `try_lattice` (`orientations`), `decode` (`soft_bits`).
- **`V` is a struct** (`x`, `y`) where the Rust has `[f32; 2]`, and `Map` is
  `Warp` (`Map` is Blood's dictionary). `Homog` and `Warp` are not `Copy`.
- **Closures kept in a variable** (`at`, `score`, `sub`, `solve`) are
  functions here, and the autocorrelation with its limits is a struct
  (`Lags`): a Blood closure is only ever an argument.
- **`VULTI_DEBUG`** and what it prints are left out.
- **`to_side`** resizes one channel at a time where the Rust holds all four.

## Secrets

`key`, `message_bits`, `coded_of`, the tile, the soft bits and `Reading` are
the key or give it away. As in the Rust, the module does not wipe them; the
seam wipes its own result buffers. `Reading` has no `Copy` and no `Show`
(so `blood lint` advises `unmarked_copy`).

## The Rust it is compared with

The release build of the pin, on this Mac. Rust's debug build can round
differently (it does not merge the sine and the cosine of an angle into one
call). These three files take neither; `Plan::new` of the base does, and its
values, kept as f32, are the same both ways for every plan up to 2^20 points
(`sincos_makes_the_same_plans_as_cos_and_sin`).
