# blood/picture

The base of Vulti's hidden picture key: ports of `picture/mod.rs` (the
`Rng`) and `picture/hidden/{image,fft,conv,par}.rs`. The rest of
`picture/hidden/` goes into this package on top of these. Tested bit for
bit against the Rust (`harness-picture/`, `seam/picture.h`). Hardened
since: HARDENING.md. No size or pixel value makes these trap, but for an
index out of range in `Gray.get`, or a `Gray` built with fewer pixels than
its sides say.

`usize` and `isize` are `u64` and `i64`. A method's first parameter is the
value (`g.blur(2.0)`).

## Signatures

`picture` (rng.blood, libm.blood):

    pub struct Rng { state: u64 }                      // Copy: pass it `mut`
    pub fn Rng.new(seed: u64) -> Rng
    pub fn Rng.next(mut r: Rng) -> u64
    pub fn Rng.f(mut r: Rng) -> f32
    pub fn Rng.range(mut r: Rng, a: f32, b: f32) -> f32
    pub fn Rng.below(mut r: Rng, n: u64) -> u64
    pub fn Rng.chance(mut r: Rng, p: f32) -> bool

    pub shareable extern service Libm { expf(f32) -> f32, cos(f64) -> f64, sin(f64) -> f64 }
    pub bundle Work = { std.tasks.Tasks, Libm }

`picture.image` (image.blood):

    pub const MAX_PIXELS: u64 = 1 << 29
    pub fn fits(w: u64, h: u64) -> bool               // ask before taking a size from outside
    pub struct Gray { w: u64, h: u64, px: Vec<f32> }
    pub fn Gray.new(w: u64, h: u64, v: f32) -> Gray
    pub fn Gray.from_rgba(rgba: [u8], w: u64, h: u64) -> Gray
    pub fn Gray.to_rgba(g: Gray) -> Vec<u8>
    pub fn Gray.get(g: Gray, x: u64, y: u64) -> f32
    pub fn Gray.sample(g: Gray, x: f32, y: f32) -> Option<f32>
    pub fn Gray.sample_clamped(g: Gray, x: f32, y: f32) -> f32
    pub fn Gray.blur(g: Gray, sigma: f32) -> Gray needs { picture.Work }
    pub fn Gray.resize(g: Gray, nw: u64, nh: u64) -> Gray needs { picture.Work }
    pub fn Gray.noise(w: u64, h: u64, scale: f32, seed: u64) -> Gray
    pub fn Gray.fbm(w: u64, h: u64, scale: f32, octaves: u32, seed: u64) -> Gray
    pub fn Gray.map(g: Gray, f: f32 -> f32) -> Gray
    pub fn Gray.zip(g: Gray, o: Gray, f: (f32, f32) -> f32) -> Gray
    pub fn Gray.crop(g: Gray, x0: u64, y0: u64, w: u64, h: u64) -> Gray
    pub fn Gray.whiten(g: Gray, sigma: f32, smooth: f32) -> Gray needs { picture.Work }

`picture.fft` (fft.blood):

    pub struct C { re: f32, im: f32 }                  // Copy, Default, Show
    pub fn C.new(re: f32, im: f32) -> C
    pub fn C.conj(c: C) -> C
    pub fn C.norm2(c: C) -> f32
    pub fn C.add(c: C, o: C) -> C
    pub fn C.sub(c: C, o: C) -> C
    pub fn C.mul(c: C, o: C) -> C
    pub struct Plan                                    // private fields
    pub fn Plan.new(n: u64) -> Plan needs { picture.Libm }   // ready says if a size is taken
    pub fn Plan.run(p: Plan, mut a: [C], inverse: bool)
    pub fn ready(len: u64, w: u64, h: u64) -> bool    // else the transforms change nothing
    pub fn fft2(mut a: [C], w: u64, h: u64, inverse: bool) needs { picture.Work }
    pub fn fft2_part(mut a: [C], w: u64, h: u64, inverse: bool,
                     row: u64 -> bool from {}, col: u64 -> bool from {}) needs { picture.Work }
    pub fn xcorr(f: [f32], g: [f32], n: u64) -> Vec<f32> needs { picture.Work }

`picture.conv` (conv.blood):

    pub const TAIL: u64 = 6
    pub fn encode(bits: [u8]) -> Vec<u8>
    pub fn decode(soft: [f32]) -> Vec<u8>

`picture.par` (par.blood):

    pub fn run_len(len: u64, w: u64) -> u64           // rows in one of at most 8 runs
    pub fn runs<T: std.Portable>(mut data: [T], w: u64, per: u64, f: (u64, mut [T]) -> () from {}) needs { std.tasks.Tasks }
    pub fn rows<T: std.Portable>(mut data: [T], w: u64, f: (u64, mut [T]) -> () from {}) needs { std.tasks.Tasks }
    pub fn map<T, R>(items: [T], f: T -> R from {}) -> Vec<R> needs { std.tasks.Tasks }

## Where the shape differs from the Rust

- **`needs`.** Threads and the C library are services. A function that uses
  them, or calls one that does, declares `needs { picture.Work }`; an
  `@export` or a test wires them:
  `provide { std.tasks.PoolTasks, picture.Libm } { g.blur(2.0) }`. An
  ordinary function may not `provide` them itself.
- **Transcendental functions** go through `picture.Libm`, never
  `std.f32.exp`, `std.f64.cos` and so on: Blood's own round differently.
  Another one needs its line in libm.blood and in package.blood's `ffi`.
- **In place**: `blur_in`, `whiten_by`, `map_in`, `zip_in` and `fft2_part_in`
  work in the picture's own place or in room the caller lends, where the Rust
  makes a new array at each step. Same numbers. A large array goes back to
  the system when it is done with, and to have another, page by page, was a
  third of a `hide`.
- **No operators on `C`**: `a.add(b)`, `a.sub(b)`, `a.mul(b)`.
- **Callbacks run on threads** (`rows`, `map`) may read what they capture
  but may not capture another callback (`worker_violation`). So `fft2_part`
  asks `row` and `col` once each, in order, before it starts.
- **The number of threads**: the blur and the transforms use at most 8, as
  par.rs does (`runs`). `rows` and `map` use the task pool's (all of the
  machine's, or `BLOOD_THREADS`). Results do not depend on it.
- **`Gray.map`** takes a plain callback; the Rust's `FnMut` is the same
  thing, since a Blood callback may write to what it captures.
- **Panics are traps**: `Gray.get` with an index out of range.
- **Speed**: fill a `Vec` with `std.Vec.filled` and write by index in the
  hot loops; a `push` for each value is not vectorised.
