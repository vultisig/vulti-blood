# Hardening of blood/picture_gallery

The faults found while porting the gallery and the attacks, fixed first in
the Rust (Vulti branch `harden-picture_gallery`, from bcfd1b8d, the last
commit of `harden-picture`; its own last commit
b373506d43521263cec6e7f9e4013fa96e070d77) and then here.

| # | What was wrong | An input that showed it | The rule now | Commit | Test (both sides unless said) |
|---|---|---|---|---|---|
| 1 | a side of 0 panicked in some scenes; the seed overflowed near the last index; no limit on the size but the bindings' own | gallery(i, 0, 4); gallery(2^64-1, 5, 3) | every index has a picture (the seed wraps); of a side of 0 or over 8192, or over 2^24 pixels, it is empty | a5f1214d | every index and size has a picture or none |
| 2 | the noise behind a scene was made whole, up to 22 times the picture, in several copies | 4096 x 4096: 5.15 GB | the noise is made a few rows at a time, each scene frees what it has used: 0.60 GB, the same pictures bit for bit | 9b9ed976 | gallery_memory.rs (Rust: at most 48 bytes a pixel); noise by rows is the whole plane's |
| 3 | Blood took 1.5 to 1.6 times the Rust's memory | the same pictures | as much as the Rust (below) | (Blood only) | measured, no test |
| 4 | the noise's strength was measured with an f32 sum, which stops growing: a larger picture had stronger noise than its thumbnail | one octave of the coast's cliffs: 1.12 times too strong at 2048 x 1536, 1.99 at 4096 x 4096 | summed as f64, row by row in order | f5ac6a36 | noise is as strong at any size |
| 5 | the pictures hung on the optimiser and on the system's f32 sine, power and exponential | an unoptimised build | worked out as f64 and rounded; whole powers in a fixed order | 07cc7e63 | every build draws the same pictures |
| 6 | whether one tree was drawn moved all after it, so a picture was not its thumbnail's | farmland at 96 x 72 and 200 x 150 | each place takes the same numbers, drawn or not | 86df0fd9 | a scene draws as many numbers at any size |
| 7 | a very wide picture's screenshot had no picture in it (it panicked, before the base's own hardening) | 4681 x 2 | at least one line, unless the picture is empty | 2985fa64 | a screenshot of any shape has a result |
| 8 | `print_photo` panicked on a span under 1 or NaN, had no limit on a large one, and read past the print where a steep lean brings the horizon into the photo | span 0.5, NaN; tilt 2 | span is held to 1..8192 (NaN: 1), tilt to -1..1 (NaN: 0) | 44cd2bdc | a photo from any distance and lean has a result |
| 9 | the turn's sine and cosine were one call or two by the build, for about one angle in 6,500 another last place | (by the sweep) | two calls | b373506d | harness/picture_gallery/tests/math.rs, functions 15 and 16; no test in Vulti |
| 10 | `shrink`, `screenshot`, `print_photo` panicked on a picture 1 pixel wide or high | 1 x 9 | fixed in the base's `resize` (blood/picture/HARDENING.md, 2); here every damage takes any picture | 50c7385f | every damage takes any picture |
| 11 | Blood's row work used the whole machine | 18 threads | at most 8 | 39642ca (base) | BLOOD_THREADS 1, 8 and 18 give the same bits |
| 12 | the comparison said SKIPPED, and passed, in a debug build or without the library | `cargo test` | a debug build runs it all; what cannot run fails unless `VB_ALLOW_SKIP=1` | (harness) | src/lib.rs `may_skip` |

The tests of 1, 2 and 4 to 8 failed before their fix. The one of 5 shows
the fault only in an unoptimised build; Vulti's own dev profile optimises
vulti-core.

## Does anything need the same picture everywhere? No.

- The key is hidden in the finished picture and read from that alone:
  `find` takes pixels, and no original (SPEC 6.18).
- The finished picture is what is kept and sent, as a PNG or JPEG
  (APP-PROTOCOL, `picture` messages).
- The apps use the index only to draw, then hide
  (`EmergencyModel.hideInGallery`, `Controller.galleryKeyPicture`). No
  index is stored or sent; thumbnails are kept in memory only.

So no stored data refers to a gallery picture, and changing one makes
nothing unreadable. Between systems a pixel may still differ, where two C
libraries' f64 functions differ and the f32 next to it is a tie: about one
call in 2^28. That was not tried on another system. On this Mac the two
ways to take a sine and a cosine agree, once rounded, for all 2^32 f32.

## Could a user's own picture reach a panic?

By the bindings, yes; from the apps, no. Before, `HiddenKey.hide` panicked
on 21846 x 16 and longer. Both apps shrink a picture to 4096 on its long
side first. It answers now (harness/picture_gallery/tests/vulti.rs). The
spans, tilts and 4681 x 2 of 7 and 8 cannot come from `hide`, which works
on sides of 16 and more and has its own fixed photos.

## Compatibility

Of the 2447 answers from before (vectors/picture_gallery.before.bin), on
both sides, checked by `the_answers_from_before_stand`:

- 2077 are the same, bit for bit; 69 are refused still.
- 172 were refused, the Rust having panicked or the seam having kept to
  what did not, and are answered now: 107 of shrink, 53 of print_photo, 5
  of screenshot, 4 of suite, 1 of gallery, 2 of the sweep.
- 46 pictures have trees elsewhere (6).
- 27 small pictures differ in 33 bytes of 418,288 (4, 5).
- 50 larger ones, kept as digests, differ (4 to 6).
- 6 of the sweep are of functions 1, 17 and 18, which stand for others now.

Against vulti-core at 336499a3 (tests/vulti.rs), but for the five pictures
whose trees moved (8, 20, 32, 44 and 18), the 48 differ by at most 0.029
levels of 255 (root mean square) at 320 x 240 and 0.80 at 2048 x 1536,
where single pixels on an edge differ by up to 90. No attack's answer
changed.

## Memory

Peak, of the whole process (`/usr/bin/time -l`), in MB:

| | Rust | Blood |
|---|---|---|
| picture 13, 2048 x 1536 | 143 | 138 |
| picture 30, 2048 x 1536 | 151 | 147 |
| picture 13, 4096 x 4096 | 645 | 633 |
| picture 30, 4096 x 4096 | 692 | 691 |
| print_photo of 2048 x 1536 | 471 | 349 |
| print_photo of 4096 x 4096 | 1944 | 1383 |

Before, picture 13 at 4096 x 4096 took 5.47 GB in Rust and 8.66 in Blood.
The bindings' limit of 4096 x 4096 can stay.

Why Blood took more: in a loop, `acc = acc.zip(n) { .. }` keeps one more
plane alive than it needs (four of 4096 x 4096 where three do; through a
function that returns the new one, three; Blood 0.0.22). `Gray.fbm` in
base/image.blood is written so, and peaks at five planes. The gallery no
longer uses it.

## Left open

- `Gray.noise` and `Gray.fbm` of the base still sum in f32.
- `print_photo` holds the print, twice the picture's size, several times
  over. `hide` gives it at most 2048 on the long side.
- `hide` of a thin picture that no key fits is slow: 16 to 33 s for 4096 x
  16, 21846 x 16 and 16 x 40000 of plain grey, in a release build on a busy
  Mac. That is hidden/mod.rs's.
- A photo at the longest span is 12288 x 9830, 483 MB. Nothing asks for it.
