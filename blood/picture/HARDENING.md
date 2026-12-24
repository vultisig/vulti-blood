# Hardening of blood/picture

The faults found while porting the base of the hidden picture key, fixed
first in the Rust (Vulti branch `harden-picture`, from 336499a3, last
commit bcfd1b8d1d4250e16a5e9542cff257dbc7de01d1)
and then here. These functions work on pictures a user chooses or
photographs: no picture size or pixel value may panic, trap or allocate
without bound.

| # | What was wrong | An input that showed it | The rule now | Commit | Test (both sides unless said) |
|---|---|---|---|---|---|
| 1 | `sample`: `x0 + 1` wrapped, the point passed as inside, the index panicked | x = 1.9e19 or infinity | outside: `None` | f591ace9 | sample far outside is none |
| 2 | `sample_clamped`, so `resize`, clamped between 0 and -0.001; past 2^24 a side rounds up as an f32 and the read went past the end | a 1 x 3 picture; one 2^24 + 4 wide | a side of 1 is held at 0; the pixel is held to the last; an empty picture reads as 0 | 50c7385f | thin and empty pictures sample and resize |
| 3 | `crop` went on into the next row past the right edge, panicked past the bottom | crop(2, 1, 4, 2) of 4 x 4 | only the part inside the picture, down to none | b3c739ef | crop is held to the picture |
| 4 | `blur` asked for an endless kernel; an empty picture, or a resize to 0, panicked; `noise` of 0 x 2^64-1 overflowed | sigma = infinity; 0 x 4; resize(0, 3) | sigma is at most 16384 (a kernel under 400 KB; no picture the reader shrinks needs over 8192); an empty picture stays empty, resized it is zeros; a NaN sigma still gives NaN pixels | 654b224f | degenerate blurs and sizes are defined |
| 5 | `fbm`: the 32nd octave's divisor was negative; the later ones began again at the first scale (release) or panicked (debug) | 40 octaves | each octave's own scale; octaves past the 32nd are left out | fb468d59 | fbm octaves past the 32nd add nothing |
| 6a | width x height wrapped: a picture whose size and pixels disagreed | 2^40 x 2^40 | at most 2^29 pixels (`MAX_PIXELS`); `fits(w, h)` asks first; a picture past it is made 0 x 0 | 4676031c | pictures too large are empty |
| 6b | `Plan::new`, `Plan::run`, `fft2`, `fft2_part`, `xcorr` panicked on a length not a power of two, sides that overflow, an array too short | fft2 of 3 x 4 | `ready(len, w, h)` asks first; otherwise the array is left as it is, and `xcorr` gives zeros | 1c577382 | other shapes are left as they are |
| 6c | 2^29 pixels cannot be allocated on a 32-bit watch | (by arithmetic) | 2^26 there | bcfd1b8d | compile-time check for armv7, not kept; Rust only |
| 7 | one NaN or infinite pixel reached the transforms and so the whole picture | one NaN pixel | `whiten`, which feeds them, gives only -3..3: 0 where it would be NaN | 6b3a4cc0 | whiten makes only numbers |
| 8a | rows of width 0 panicked | rows(data, 0, f) | no rows | 490e6794 | rows of no width are none |
| 8b | a thread the system would not start panicked the work | a stack of 2^60 bytes | the calling thread works too, and does what no other can | 62990018 | work_is_done_when_no_thread_starts (Rust only: Blood's pool runs the work inline) |
| 9 | `Rng::below(0)` divided by zero | below(0) | 0, one number drawn | ba506058 | below nothing is zero and still draws |
| 10 | the decoder freed its path table, from which the key can be read, as it was | any decode: 10,194 of 10,624 bytes left | wiped first | 3cb7aaeb | harness-picture/tests/wipe.rs (Rust only: Blood's allocator cannot be watched) |

Each test but those of 6c, 8b and 10 was run before its fix, in debug and
release, and failed. 8b's calls a function the fix made, so it could not
run before it; that `Scope::spawn` panics is from Rust's documentation.
10's was run against the file before and after.

## Compatibility

Nothing here is stored or sent. Of the 1165 answers recorded before
(vectors/picture.before.bin), on both sides, checked by
`the_answers_from_before_stand`:

- 951 are the same, bit for bit; 47 are refused still.
- 156 were refused by the seam because the Rust panicked, and are
  answered now.
- 10 of `whiten` differ: 4260 values that were NaN are 0, every other
  value the same bit for bit (issue 7).
- 1 `crop` past the right edge differs (issue 3).

Two more results differ, outside those answers: `fbm` of over 32 octaves
in a release build, and a blur of sigma over 16384. Vulti asks for
neither (at most 6 octaves). A picture over 2^29 pixels is made empty
where a large enough machine could work on it; no app can hand one over
through the bindings, which count its bytes in an i32.

## Where NaN can come from

`from_rgba` makes only numbers, and blurs and resizes of numbers in 0..1
stay numbers. A `Gray` built or mapped by hand may hold anything; `blur`,
`resize`, `sample` and the transforms pass it on without a trap, and
`whiten` ends it. Which NaN comes out (its bits) still differs between
debug Rust, release Rust and Blood for `blur`, `sample` and `fft2_part`:
Rust does not promise it, and nothing reads it.

## Threads

The blur and the transforms use at most 8 threads now, as in Rust: they
hand out at most 8 runs of rows (`picture.par.runs`). Seen on this
18-CPU Mac: 9 threads added by a blur, 18 by `par.map`.

`par.rows` and `par.map` cannot be held to 8 without changing their
signatures. They use the pool's width, one thread for each CPU. A phone
with 8 CPUs gains nothing from a cap. Each thread reserves an 8 MiB stack,
of which only what is touched takes memory (not measured on a phone).

A host app can cap the pool: `setenv("BLOOD_THREADS", "4", 1)` before the
first call that uses threads. It is read once in a process, at that call:
set to 2 and later 12, the pool stayed at 2; set to 2 after a first call,
it stayed at 18. 0 counts as unset.

tools/tasks-forward.blood is the smallest program that shows why a
`Tasks` layer cannot do it (`sealed_field_write: scope_enter`), for
reporting. It is a package of its own, so `picture` still checks.

## Speed

- **`to_rgba`** was not slow for `std.f32.round`: that compiles to vector
  code without branches, and leaving the rounding out saved about a tenth.
  Three byte stores a pixel, each checked against the bounds, kept the
  loop from being vectorised in the library. One 4-byte store, in blocks
  of 64 pixels whose bounds are known: from 2.5 times the Rust's time to
  1.1 to 1.2. What is left would need `f32_round` as an intrinsic (one
  instruction, not nine) and a way to fill a new `Vec` once, not zero it
  first.
- **`decode`** comes to each state from its two predecessors, where the
  Rust goes from each to its two successors: the same sums in the same
  order. From 1.2 to 1.3 times the Rust's time for a key to 0.6, and to
  0.3 for 16,000 bits. The Rust could do the same.
- The Rust's wiping costs its `decode` about 9% (3 us a key). Its other
  operations timed the same within the noise of a busy machine.

## Left open

- **`Rng` is still Copy**, so a copy repeats its numbers. The cure changes
  the declaration in README.md, so it waits: drop `@derive(Copy)` and add
  `priv once: [str; 0] = []`. An empty array of a type that is not Copy
  takes no room, and lint asks for nothing. Tried on copies of picture,
  picture_gallery and picture_key: all three check with no other change.
- **Errors.** `Gray.new`, `Plan.new`, `fft2` and `xcorr` cannot return one
  with their signatures; hence `fits` and `ready` to ask first.
- **`zip` of pictures of different sizes** gives one with too few pixels,
  which a later blur or sample panics on. Nothing in Vulti does it, and
  another result would change what it answers today.
- **Time.** Memory is bounded, but a blur's time is pixels times kernel:
  a picture 16 high and 2^25 wide would take the reader hours. The caller
  has to refuse such shapes (hidden/mod.rs).
- **Copies of the picture** are not wiped. The picture carries the key,
  and so do the planes made from it and the soft values. In Blood the
  decoder's 64 path scores are not wiped either (std wipes only bytes).
