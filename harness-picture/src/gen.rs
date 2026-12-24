//! Inputs: the fixed cases the vectors are made of, and random ones.
//! Deterministic: everything comes from [`vb_kit::Rng`] and the reference.

use crate::api::{Case, OPS};
use crate::picture::hidden::conv;
use vb_kit::{Frame, Rng};

/// How many cases vectors/picture.before.bin has.
pub const BEFORE: usize = 1165;

/// What an image is made of.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Flat,
    Noise,
    Gradient,
    /// 0..1 values as an 8-bit picture has them, smooth with some texture.
    Picture,
    /// Both zeros, subnormals, and magnitudes up to the largest.
    Extreme,
    /// Noise with infinities and NaN in it.
    NotFinite,
}

pub const KINDS: [Kind; 6] = [
    Kind::Flat,
    Kind::Noise,
    Kind::Gradient,
    Kind::Picture,
    Kind::Extreme,
    Kind::NotFinite,
];

pub fn bits(x: f32) -> u64 {
    x.to_bits() as u64
}

const EXTREME: [f32; 12] = [
    0.0,
    -0.0,
    1.0,
    -1.0,
    f32::MIN_POSITIVE,
    1e-45,
    -1e-40,
    f32::MAX,
    f32::MIN,
    1e20,
    -3e19,
    f32::EPSILON,
];

fn value(r: &mut Rng, kind: Kind, x: usize, y: usize, w: usize, h: usize, base: f32) -> f32 {
    match kind {
        Kind::Flat => base,
        Kind::Noise => r.f32_unit() * 2.0 - 1.0,
        Kind::Gradient => x as f32 / w as f32 * 0.7 + y as f32 / h as f32 * 0.3,
        Kind::Picture => {
            let s = (x as f32 * 0.11).sin() * 0.2 + (y as f32 * 0.07).cos() * 0.2 + 0.5;
            ((s + r.f32_unit() * 0.1) * 255.0).round() / 255.0
        }
        Kind::Extreme => *r.pick(&EXTREME),
        Kind::NotFinite => match r.below(40) {
            0 => f32::INFINITY,
            1 => f32::NEG_INFINITY,
            2 => f32::NAN,
            _ => r.f32_unit(),
        },
    }
}

pub fn floats(r: &mut Rng, kind: Kind, w: usize, h: usize) -> Vec<f32> {
    let base = r.f32_unit();
    let mut v = Vec::with_capacity(w * h);
    for y in 0..h {
        for x in 0..w {
            v.push(value(r, kind, x, y, w, h, base));
        }
    }
    v
}

pub fn f32_list(v: &[f32]) -> Vec<u8> {
    v.iter().flat_map(|x| x.to_bits().to_le_bytes()).collect()
}

pub fn image(r: &mut Rng, kind: Kind, w: usize, h: usize) -> Vec<u8> {
    let mut f = Frame::new();
    f.u32(w as u32).u32(h as u32).raw(&f32_list(&floats(r, kind, w, h)));
    f.into_vec()
}

/// A CARRAY; `real` leaves the imaginary parts zero.
pub fn carray(r: &mut Rng, kind: Kind, w: usize, h: usize, real: bool) -> Vec<u8> {
    let re = floats(r, kind, w, h);
    let im = floats(r, kind, w, h);
    let mut f = Frame::new();
    f.u32(w as u32).u32(h as u32);
    for (a, b) in re.iter().zip(&im) {
        f.f32(*a).f32(if real { 0.0 } else { *b });
    }
    f.into_vec()
}

/// Coded bits of a random message as soft values at `noise` (0 for none),
/// one in `flip` of them (0 for none) with its sign turned.
pub fn soft(r: &mut Rng, len: usize, noise: f32, flip: u64) -> Vec<f32> {
    let msg: Vec<u8> = (0..len).map(|_| r.below(2) as u8).collect();
    conv::encode(&msg)
        .iter()
        .map(|&c| {
            let n = (0..12).map(|_| r.f32_unit()).sum::<f32>() - 6.0;
            let v = if c == 1 { 1.0 } else { -1.0 } + n * noise;
            if flip > 0 && r.chance(1, flip) {
                -v
            } else {
                v
            }
        })
        .collect()
}

/// Points inside, on and beyond the edges of a `w` x `h` image.
fn points(r: &mut Rng, w: usize, h: usize, n: usize) -> Vec<u8> {
    let mut v = Vec::with_capacity(2 * n);
    for _ in 0..n {
        for side in [w, h] {
            v.push(match r.below(12) {
                0 => r.below(side as u64 + 2) as f32,
                1 => (side - 1) as f32,
                2 => -r.f32_unit(),
                3 => *r.pick(&[-0.0, f32::NAN, f32::NEG_INFINITY, 1e10, 1.8e19, 1e-45, f32::MIN]),
                4 => (side - 1) as f32 - r.f32_unit() * 2e-3,
                _ => r.f32_unit() * side as f32,
            });
        }
    }
    f32_list(&v)
}

fn mask(r: &mut Rng, n: usize) -> Vec<u8> {
    let of = r.range(1, 5);
    (0..n).map(|_| (r.below(of) == 0) as u8).collect()
}

const SIGMAS: [f32; 12] = [
    0.0, -1.0, 0.29999, 0.3, 0.5, 1.0, 1.7, 3.3333333, 8.0, 20.0, f32::NEG_INFINITY, f32::NAN,
];

/// A random case of operation `op`, its images up to about `side` wide.
fn random_case(r: &mut Rng, op: &str, kind: Kind, side: u64) -> Case {
    let w = r.range(2, side) as usize;
    let h = r.range(2, side) as usize;
    let sigma = |r: &mut Rng| {
        if r.chance(1, 4) {
            *r.pick(&SIGMAS)
        } else {
            0.2 + r.f32_unit() * 9.0
        }
    };
    let pow2 = |r: &mut Rng| 1usize << r.below(64 - side.leading_zeros() as u64);
    match op {
        "rng" => Case::new(op, vec![], {
            let n = match r.below(4) {
                0 => 1,
                1 => u64::MAX - r.below(9),
                _ => r.range(1, 5000),
            };
            vec![
                r.next_u64(),
                r.range(1, 60),
                bits(r.f32_unit() * 10.0 - 5.0),
                bits(*r.pick(&[7.5, 1e30, -0.0, f32::INFINITY, 0.1])),
                n,
                bits(r.f32_unit()),
            ]
        }),
        "from_rgba" => {
            let len = match r.below(4) {
                0 => r.below(4 * (w * h) as u64 + 9) as usize,
                _ => 4 * w * h,
            };
            Case::new(op, vec![r.bytes(len)], vec![w as u64, h as u64])
        }
        "to_rgba" => Case::new(op, vec![image(r, kind, w, h)], vec![]),
        "sample" => {
            let n = r.range(1, 60) as usize;
            Case::new(op, vec![image(r, kind, w, h), points(r, w, h, n)], vec![])
        }
        "blur" => {
            let s = sigma(r);
            Case::new(op, vec![image(r, kind, w, h)], vec![bits(s)])
        }
        "resize" => {
            let (nw, nh) = (r.range(1, side), r.range(1, side));
            Case::new(op, vec![image(r, kind, w, h)], vec![nw, nh])
        }
        "noise" | "fbm" => {
            let s = match r.below(8) {
                0 => *r.pick(&[0.0, -3.0, f32::NAN, f32::INFINITY, 1.0, 1e-3]),
                _ => r.f32_unit() * 60.0,
            };
            let mut n = vec![w as u64, h as u64, bits(s)];
            if op == "fbm" {
                n.push(r.below(7));
            }
            n.push(r.next_u64());
            Case::new(op, vec![], n)
        }
        "crop" => {
            let (cw, ch) = (r.range(0, w as u64 + 1), r.range(0, h as u64 + 1));
            let x0 = r.below(w as u64 - cw + 2);
            let y0 = r.below(h as u64 - ch + 1);
            Case::new(op, vec![image(r, kind, w, h)], vec![x0, y0, cw, ch])
        }
        "whiten" => {
            let (s, m) = (sigma(r), sigma(r) / 4.0);
            Case::new(op, vec![image(r, kind, w, h)], vec![bits(s), bits(m)])
        }
        "fft2" => {
            let (w, h, real) = (pow2(r), pow2(r), r.chance(1, 2));
            Case::new(op, vec![carray(r, kind, w, h, real)], vec![r.below(2)])
        }
        "fft2_part" => {
            let (w, h, real) = (pow2(r), pow2(r), r.chance(1, 2));
            let a = carray(r, kind, w, h, real);
            let (rows, cols) = (mask(r, h), mask(r, w));
            Case::new(op, vec![a, rows, cols], vec![r.below(2)])
        }
        "xcorr" => {
            let n = pow2(r);
            let f = f32_list(&floats(r, kind, n, n));
            let g = f32_list(&floats(r, Kind::Noise, n, n));
            Case::new(op, vec![f, g], vec![n as u64])
        }
        "conv_encode" => {
            let n = r.below(300) as usize;
            let any = r.chance(1, 5);
            let b = r.bytes(n);
            let b = b.iter().map(|x| if any { *x } else { x & 1 }).collect();
            Case::new(op, vec![b], vec![])
        }
        "conv_decode" => {
            let len = r.below(400) as usize;
            let (noise, flip) = (r.f32_unit() * 1.2, *r.pick(&[0, 0, 5, 17, 60]));
            let mut v = soft(r, len, noise, flip);
            v.truncate(v.len() - r.below(3) as usize);
            if r.chance(1, 4) {
                for x in &mut v {
                    *x = value(r, kind, 0, 0, 1, 1, *x);
                }
            }
            Case::new(op, vec![f32_list(&v)], vec![])
        }
        "par_map" => {
            let n = r.range(1, 500) as usize;
            Case::new(op, vec![r.bytes(4 * n)], vec![])
        }
        _ => unreachable!("{op}"),
    }
}

const HARD_SIGMAS: [f32; 9] = [
    f32::INFINITY, f32::MAX, 16384.0, 16385.0, 5000.0, f32::NAN, f32::NEG_INFINITY, 0.3, 400.0,
];
const FAR: [f32; 6] = [f32::INFINITY, f32::MAX, 1.8446744e19, 1.8446742e19, 9.3e18, 1e10];
const SIZES: [u64; 12] =
    [0, 1, 2, 3, 16384, 16385, 1 << 15, 1 << 29, 1 << 32, 1 << 40, u64::MAX - 1, u64::MAX];

/// A case of what the port once refused, because the Rust panicked there:
/// empty and thin images, sizes past the largest, blurs without end, points
/// and crops far outside, transforms of sizes they cannot take.
fn hard_case(r: &mut Rng, op: &str, kind: Kind) -> Case {
    let (w, h) = (r.below(5) as usize, r.below(5) as usize);
    let img = image(r, kind, w, h);
    let sigma = |r: &mut Rng| bits(*r.pick(&HARD_SIGMAS));
    let size = |r: &mut Rng| *r.pick(&SIZES);
    match op {
        "rng" => Case::new(op, vec![], vec![r.next_u64(), r.range(1, 9), 0, bits(f32::MAX), 0, bits(f32::NAN)]),
        "from_rgba" => Case::new(op, vec![r.bytes(70)], vec![size(r), size(r)]),
        "to_rgba" => Case::new(op, vec![img], vec![]),
        "sample" => {
            let n = 2 * r.range(1, 20);
            let v: Vec<f32> = (0..n)
                .map(|_| if r.chance(1, 2) { *r.pick(&FAR) } else { r.f32_unit() * 6.0 - 1.0 })
                .collect();
            Case::new(op, vec![img, f32_list(&v)], vec![])
        }
        "blur" => Case::new(op, vec![img], vec![sigma(r)]),
        "resize" => {
            let n = if r.chance(1, 2) { [r.below(9), r.below(9)] } else { [size(r), size(r)] };
            Case::new(op, vec![img], n.to_vec())
        }
        "noise" => Case::new(op, vec![], vec![size(r), size(r), bits(4.0), 1]),
        "fbm" => {
            let (n, oct) = (r.below(40), *r.pick(&[31, 32, 33, 64, 1 << 20, (1 << 32) - 1, 1 << 32]));
            let s = *r.pick(&[3.0, 1e12, f32::INFINITY, f32::MAX]);
            let (w, h) = if r.chance(1, 2) { (n, 7) } else { (size(r), size(r)) };
            Case::new(op, vec![], vec![w, h, bits(s), oct, r.next_u64()])
        }
        "crop" => {
            let mut n = || if r.chance(1, 2) { r.below(7) } else { size(r) };
            let n = vec![n(), n(), n(), n()];
            Case::new(op, vec![img], n)
        }
        "whiten" => Case::new(op, vec![img], vec![sigma(r), sigma(r)]),
        "fft2" => Case::new(op, vec![carray(r, kind, w, h, false)], vec![r.below(2)]),
        "fft2_part" => {
            let (rows, cols) = (mask(r, h), mask(r, w));
            Case::new(op, vec![carray(r, kind, w, h, false), rows, cols], vec![r.below(2)])
        }
        "xcorr" => {
            let (a, b) = (r.range(1, 40) as usize, r.below(40) as usize);
            let f = f32_list(&floats(r, kind, a, 1));
            let g = f32_list(&floats(r, kind, b, 1));
            let n = if r.chance(1, 2) { r.below(7) } else { size(r) };
            Case::new(op, vec![f, g], vec![n])
        }
        "conv_encode" => Case::new(op, vec![vec![0xFF; w]], vec![]),
        "conv_decode" => {
            let odd = [f32::NAN, f32::INFINITY, f32::NEG_INFINITY, f32::MAX, 0.0, -1.0];
            let v: Vec<f32> = (0..r.below(90)).map(|_| *r.pick(&odd)).collect();
            Case::new(op, vec![f32_list(&v)], vec![])
        }
        "par_map" => Case::new(op, vec![vec![7; 4 * (1 + w)]], vec![]),
        _ => unreachable!("{op}"),
    }
}

/// `n` random cases, the operations in turn; one in three hard
/// ([`hard_case`]), about one in twelve of the others large enough to run
/// on threads, one in twenty with an argument damaged.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|i| {
            let kind = *r.pick(&KINDS);
            let side = if r.chance(1, 12) { 512 } else { 72 };
            let op = OPS[i % OPS.len()];
            let mut c = if r.chance(1, 3) {
                hard_case(&mut r, op, kind)
            } else {
                random_case(&mut r, op, kind, side)
            };
            if r.chance(1, 20) {
                damage(&mut r, &mut c);
            }
            c
        })
        .collect()
}

fn damage(r: &mut Rng, c: &mut Case) {
    if !c.slices.is_empty() && r.chance(2, 3) {
        let i = r.below(c.slices.len() as u64) as usize;
        r.damage(&mut c.slices[i]);
    } else if !c.nums.is_empty() {
        let i = r.below(c.nums.len() as u64) as usize;
        c.nums[i] = *r.pick(&[0, 1, 33, 1 << 32, u64::MAX, 3]);
    }
}

/// The cases of the vectors file: first those of picture.before.bin, in
/// its order, then those the hardening added.
pub fn vector_cases() -> Vec<Case> {
    let mut r = Rng::new(0x7069_6374_7572_6531);
    let mut v = Vec::new();

    for seed in [0, 1, 7, 0x9E37_79B9_7F4A_7C15, u64::MAX] {
        for n in [1, 2, 1000, u64::MAX] {
            let p = bits(0.3);
            v.push(Case::new("rng", vec![], vec![seed, 20, bits(-2.5), bits(7.25), n, p]));
        }
    }
    let r_ = &mut r;
    // Every operation that takes an image, over every kind and some sizes:
    // the smallest, wide, tall, square, powers of two and not.
    let sizes = [(1, 1), (1, 7), (9, 1), (2, 2), (3, 2), (16, 16), (31, 17), (13, 40), (64, 32)];
    for kind in KINDS {
        for (w, h) in sizes {
            let img = image(r_, kind, w, h);
            v.push(Case::new("to_rgba", vec![img.clone()], vec![]));
            let s = *r_.pick(&SIGMAS);
            v.push(Case::new("blur", vec![img.clone()], vec![bits(s)]));
            v.push(Case::new("blur", vec![img.clone()], vec![bits(1.3)]));
            v.push(Case::new("whiten", vec![img.clone()], vec![bits(2.5), bits(0.6)]));
            // 1 wide or high: refused.
            for (nw, nh) in [(w, h), (2 * w + 1, h), (w / 2 + 1, h / 3 + 1), (1, 1)] {
                v.push(Case::new("resize", vec![img.clone()], vec![nw as u64, nh as u64]));
            }
            let pts = if w > 1 && h > 1 { points(r_, w, h, 40) } else { f32_list(&[0.0, 0.0]) };
            v.push(Case::new("sample", vec![img.clone(), pts], vec![]));
            for (x0, y0, cw, ch) in [(0, 0, w, h), (w / 2, h / 2, w - w / 2, h - h / 2), (0, 0, 0, 0), (1, 0, w, h)] {
                let n = [x0, y0, cw, ch].map(|x| x as u64).to_vec();
                v.push(Case::new("crop", vec![img.clone()], n));
            }
        }
        for (w, h) in [(1, 1), (2, 1), (1, 2), (4, 4), (32, 8), (8, 64)] {
            for inverse in [0, 1] {
                let a = carray(r_, kind, w, h, false);
                v.push(Case::new("fft2", vec![a.clone()], vec![inverse]));
                let (rows, cols) = (mask(r_, h), mask(r_, w));
                v.push(Case::new("fft2_part", vec![a, rows, cols], vec![inverse]));
            }
        }
        for n in [1usize, 2, 8, 32] {
            let f = f32_list(&floats(r_, kind, n, n));
            let g = f32_list(&floats(r_, kind, n, n));
            v.push(Case::new("xcorr", vec![f, g], vec![n as u64]));
        }
        for n in [0, 1, 17, 18, 19, 21, 90] {
            let f = f32_list(&floats(r_, kind, n, 1));
            v.push(Case::new("conv_decode", vec![f], vec![]));
        }
    }
    // Every sigma, on one image narrower than most of the kernels.
    let img = image(r_, Kind::Picture, 23, 11);
    for s in SIGMAS {
        v.push(Case::new("blur", vec![img.clone()], vec![bits(s)]));
        v.push(Case::new("whiten", vec![img.clone()], vec![bits(s), bits(1.0)]));
        v.push(Case::new("whiten", vec![img.clone()], vec![bits(2.0), bits(s)]));
    }
    for (w, h) in [(1, 1), (16, 16), (7, 3), (3, 30), (0, 0), (0, 4)] {
        let full = r_.bytes(4 * w * h);
        let (w, h) = (w as u64, h as u64);
        v.push(Case::new("from_rgba", vec![full.clone()], vec![w, h]));
        v.push(Case::new("from_rgba", vec![full[..full.len() / 2].to_vec()], vec![w, h]));
        v.push(Case::new("from_rgba", vec![[&full[..], &[1, 2, 3, 4, 5]].concat()], vec![w, h]));
        for s in [0.5, 1.0, 3.7, 40.0, 0.0, -1.0, f32::NAN, f32::INFINITY] {
            v.push(Case::new("noise", vec![], vec![w, h, bits(s), 11]));
        }
        for oct in [0, 1, 2, 5, 31, 32] {
            v.push(Case::new("fbm", vec![], vec![w, h, bits(9.0), oct, 12]));
        }
    }
    for n in [0, 1, 5, 160, 400] {
        let b = r_.bytes(n);
        v.push(Case::new("conv_encode", vec![b.iter().map(|x| x & 1).collect()], vec![]));
        v.push(Case::new("conv_encode", vec![b], vec![]));
    }
    for len in [0, 1, 160, 300] {
        for (noise, flip) in [(0.0, 0), (0.6, 0), (0.6, 17), (1.5, 9)] {
            let s = soft(r_, len, noise, flip);
            v.push(Case::new("conv_decode", vec![f32_list(&s)], vec![]));
        }
    }
    for n in [1, 2, 7, 8, 9, 100] {
        v.push(Case::new("par_map", vec![r_.bytes(4 * n)], vec![]));
    }
    // Large enough for threads (65,536 values).
    let big = image(r_, Kind::Picture, 300, 219);
    v.push(Case::new("blur", vec![big.clone()], vec![bits(2.2)]));
    v.push(Case::new("whiten", vec![big], vec![bits(3.0), bits(0.7)]));
    let a = carray(r_, Kind::Noise, 256, 256, true);
    v.push(Case::new("fft2", vec![a], vec![0]));
    // Malformed: lengths, sizes past the limits, numbers out of range.
    let img = image(r_, Kind::Noise, 4, 4);
    let car = carray(r_, Kind::Noise, 4, 4, false);
    let huge = [16385u32, 0].iter().flat_map(|x| x.to_le_bytes()).collect::<Vec<u8>>();
    let six = carray(r_, Kind::Noise, 6, 4, false);
    let f4 = f32_list(&[0.0; 16]);
    for bad in [vec![], img[..7].to_vec(), img[..70].to_vec(), [&img[..], &[0]].concat(), huge] {
        v.push(Case::new("to_rgba", vec![bad.clone()], vec![]));
        v.push(Case::new("blur", vec![bad.clone()], vec![bits(1.0)]));
        v.push(Case::new("resize", vec![bad.clone()], vec![2, 2]));
        v.push(Case::new("crop", vec![bad.clone()], vec![0, 0, 1, 1]));
        v.push(Case::new("whiten", vec![bad.clone()], vec![bits(1.0), bits(1.0)]));
        v.push(Case::new("sample", vec![bad.clone(), f4.clone()], vec![]));
        v.push(Case::new("fft2", vec![bad], vec![0]));
    }
    v.push(Case::new("rng", vec![], vec![1, 0, 0, 0, 1, 0]));
    v.push(Case::new("rng", vec![], vec![1, 5, 0, 0, 0, 0]));
    v.push(Case::new("rng", vec![], vec![1, 5, 1 << 32, 0, 1, 0]));
    v.push(Case::new("blur", vec![img.clone()], vec![1 << 32]));
    v.push(Case::new("blur", vec![img.clone()], vec![bits(4097.0)]));
    v.push(Case::new("blur", vec![img.clone()], vec![bits(f32::INFINITY)]));
    v.push(Case::new("resize", vec![img.clone()], vec![0, 3]));
    v.push(Case::new("resize", vec![img.clone()], vec![3, 16385]));
    v.push(Case::new("sample", vec![img.clone(), vec![]], vec![]));
    v.push(Case::new("sample", vec![img.clone(), vec![0; 12]], vec![]));
    v.push(Case::new("sample", vec![img.clone(), f32_list(&[f32::INFINITY, 0.0])], vec![]));
    v.push(Case::new("crop", vec![img.clone()], vec![1, 0, 4, 4]));
    v.push(Case::new("crop", vec![img.clone()], vec![2, 1, 4, 2]));
    v.push(Case::new("crop", vec![img], vec![u64::MAX, 0, 1, 1]));
    v.push(Case::new("noise", vec![], vec![16384, 8192, bits(1.0), 1]));
    v.push(Case::new("fbm", vec![], vec![2, 2, bits(1.0), 33, 1]));
    v.push(Case::new("from_rgba", vec![vec![]], vec![u64::MAX, u64::MAX]));
    v.push(Case::new("fft2", vec![six], vec![0]));
    v.push(Case::new("fft2", vec![car.clone()], vec![2]));
    v.push(Case::new("fft2_part", vec![car.clone(), vec![1; 3], vec![1; 4]], vec![0]));
    v.push(Case::new("fft2_part", vec![car, vec![1; 4], vec![1; 5]], vec![0]));
    v.push(Case::new("xcorr", vec![f4.clone(), f4.clone()], vec![3]));
    v.push(Case::new("xcorr", vec![f4.clone(), f4], vec![8]));
    v.push(Case::new("conv_decode", vec![vec![0; 13]], vec![]));
    v.push(Case::new("par_map", vec![vec![]], vec![]));
    assert_eq!(v.len(), BEFORE);

    // Hardening: every operation's hard cases, over every kind.
    for op in OPS {
        for i in 0..36 {
            v.push(hard_case(r_, op, KINDS[i % KINDS.len()]));
        }
    }
    v.push(Case::new("rng", vec![], vec![1, 5, 0, 0, 1 << 40, 1 << 33]));
    // Refused still: lists that are not whole floats, or no list.
    for (f, g) in [(vec![], vec![0; 4]), (vec![0; 7], vec![0; 4]), (vec![0; 4], vec![0; 5])] {
        v.push(Case::new("xcorr", vec![f, g], vec![1]));
    }
    // Thin images shrunk hard, and narrow ones large enough for threads.
    for (w, h) in [(1, 3000), (3000, 1)] {
        let img = image(r_, Kind::Picture, w, h);
        for (nw, nh) in [(1, 1), (3, 40), (40, 3)] {
            v.push(Case::new("resize", vec![img.clone()], vec![nw, nh]));
        }
    }
    for (w, h) in [(4, 16384), (16384, 4), (9000, 8)] {
        let img = image(r_, Kind::Picture, w, h);
        v.push(Case::new("whiten", vec![img], vec![bits(3.0), bits(0.7)]));
    }
    v
}
