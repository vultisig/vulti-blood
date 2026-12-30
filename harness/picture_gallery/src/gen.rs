//! Inputs: the fixed cases the vectors are made of, and random ones.
//! Deterministic: everything comes from [`vb_kit::Rng`].

use crate::api::{Case, OPS};
use vb_kit::{Frame, Rng};

/// What an image is made of.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Flat,
    /// 0..1.
    Noise,
    Gradient,
    /// 0..1 values as an 8-bit picture has them, smooth with some texture.
    Picture,
    /// Both zeros, subnormals, magnitudes up to the largest, infinities
    /// and NaN among ordinary values.
    Extreme,
}

pub const KINDS: [Kind; 5] = [Kind::Flat, Kind::Noise, Kind::Gradient, Kind::Picture, Kind::Extreme];

pub fn bits(x: f32) -> u64 {
    x.to_bits() as u64
}

const EXTREME: [f32; 14] = [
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
    f32::INFINITY,
    f32::NEG_INFINITY,
    f32::NAN,
];

pub fn image(r: &mut Rng, kind: Kind, w: usize, h: usize) -> Vec<u8> {
    let base = r.f32_unit();
    let mut f = Frame::new();
    f.u32(w as u32).u32(h as u32);
    for y in 0..h {
        for x in 0..w {
            f.f32(match kind {
                Kind::Flat => base,
                Kind::Noise => r.f32_unit(),
                Kind::Gradient => x as f32 / w as f32 * 0.7 + y as f32 / h as f32 * 0.3,
                Kind::Picture => {
                    let s = (x as f32 * 0.11).sin() * 0.2 + (y as f32 * 0.07).cos() * 0.2 + 0.5;
                    ((s + r.f32_unit() * 0.1) * 255.0).round() / 255.0
                }
                Kind::Extreme if r.chance(1, 8) => *r.pick(&EXTREME),
                Kind::Extreme => r.f32_unit(),
            });
        }
    }
    f.into_vec()
}

/// The functions of the seam's `math`, by number.
pub const MATH: [&str; 20] = [
    "math cos", "math gallery sin", "math ln", "math powf", "math hypot", "math powi", "math rem_euclid",
    "math %", "math round", "math floor", "math fract", "math max", "math min", "math total_cmp",
    "math signum", "math sin of degrees", "math cos of degrees",
    "math gallery cos", "math gallery powf", "math gallery exp",
];

/// `n` pairs for math function `which`: half of them in the ranges the
/// pictures use, the rest any bits at all.
pub fn math_lists(r: &mut Rng, which: u64, n: usize, round: u64) -> (Vec<u8>, Vec<u8>) {
    // The exponents the gallery and the attacks raise to.
    const POWERS: [f32; 6] = [1.3, 1.6, 1.5, 0.8, 0.7, 1.15];
    let (mut xs, mut ys) = (Frame::new(), Frame::new());
    for _ in 0..n {
        let any = |r: &mut Rng| f32::from_bits(r.next_u64() as u32);
        let near = round % 2 == 0;
        let x = match which {
            _ if r.chance(1, 50) => *r.pick(&EXTREME),
            2 | 3 | 18 if near => r.f32_unit(),
            19 if near => r.f32_unit() * -10.0,
            6 if near => r.f32_unit() * 900.0 - 200.0,
            8 | 9 | 10 if near => (r.f32_unit() * 600.0 - 300.0) * 2.0f32.powi(-(r.below(9) as i32)),
            _ if near => r.f32_unit() * 60.0 - 30.0,
            _ => any(r),
        };
        let y = match which {
            3 | 18 if near => *r.pick(&POWERS),
            5 => f32::from_bits(r.below(if near { 7 } else { 65 }) as u32),
            6 if near => *r.pick(&[360.0, 2048.0, 37.0, 1.0]),
            6 => match any(r) {
                0.0 => 1.0,
                y => y,
            },
            7 if near => 2.0,
            _ if r.chance(1, 50) => *r.pick(&EXTREME),
            _ if r.chance(1, 50) => x,
            _ if near => r.f32_unit() * 60.0 - 30.0,
            _ => any(r),
        };
        xs.f32(x);
        ys.f32(y);
    }
    (xs.into_vec(), ys.into_vec())
}

/// What is no distance and no lean, held to one that is.
const WILD: [f32; 12] = [
    0.0, -0.0, 0.5, 0.99, -3.0, -1e30, 1.0, 1.01, 2.0, -5.0, f32::NEG_INFINITY, f32::NAN,
];

/// A photo's span, tilt and turn: tests.rs's and the suite's, the ends of
/// what a camera can do and past them, and anything between. (A span past
/// 8192 is held to it: a photo of 483 MB, left to tests/hardening.rs.)
fn photo_args(r: &mut Rng, span: f32) -> Vec<u64> {
    let span = match r.below(12) {
        0 => *r.pick(&WILD),
        1 => 1.0 + r.f32_unit() * 8.0,
        _ => 8.0 + r.f32_unit() * (span - 8.0),
    };
    let tilt = match r.below(6) {
        0 => *r.pick(&[0.0, -0.0, 1.0, -1.0]),
        5 => *r.pick(&[1.5, -4.0, 10.0, 1e30, f32::INFINITY, f32::NEG_INFINITY, f32::NAN]),
        1 => r.f32_unit() * 2.0 - 1.0,
        _ => *r.pick(&[0.15, 0.2, 0.3]),
    };
    let rot = match r.below(12) {
        0 => *r.pick(&[0.0, 90.0, 180.0, -270.0, 1e9]),
        1 => *r.pick(&[f32::NAN, f32::INFINITY, -0.0]),
        2 | 3 => r.f32_unit() * 720.0 - 360.0,
        _ => *r.pick(&[4.0, -3.0, 8.0, 5.0]),
    };
    vec![r.below(2), bits(span), bits(tilt), bits(rot), r.next_u64()]
}

/// A random case of operation `op`, generated pictures and photos up to
/// about `side` on a side.
fn random_case(r: &mut Rng, op: &str, side: u64) -> Case {
    let kind = *r.pick(&KINDS);
    let (w, h) = match r.below(8) {
        0 => (r.range(1, 6), r.range(1, side)),
        1 => (r.range(1, side), r.range(1, 6)),
        _ => (r.range(1, side), r.range(1, side)),
    };
    // Now and then no pixels at all.
    let (iw, ih) = match r.below(30) {
        0 => (0, h),
        1 => (w, 0),
        2 => (0, 0),
        _ => (w, h),
    };
    let img = |r: &mut Rng| image(r, kind, iw as usize, ih as usize);
    match op {
        "info" => Case::new(op, vec![], vec![]),
        "style_of" | "variant_of" | "name_of" => {
            let n = if r.chance(1, 4) { r.next_u64() } else { r.below(100) };
            Case::new(op, vec![], vec![n])
        }
        "style_name" => Case::new(op, vec![], vec![r.below(14)]),
        "suite_name" => Case::new(op, vec![], vec![r.below(10)]),
        "gallery" => Case::new(op, vec![], vec![if r.chance(1, 8) { r.next_u64() } else { r.below(48) }, w, h]),
        "render" => {
            let variant = if r.chance(1, 8) { r.next_u64() } else { r.below(4) };
            Case::new(op, vec![], vec![r.below(12), variant, r.next_u64(), w, h])
        }
        "jpeg" => {
            let q = match r.below(6) {
                0 => *r.pick(&[0, 1, 49, 50, 51, 99, 100, 101, u32::MAX as u64]),
                1 => *r.pick(&[60, 70, 85]),
                _ => r.range(1, 101),
            };
            Case::new(op, vec![img(r)], vec![q])
        }
        "noise" => {
            let s = match r.below(6) {
                0 => *r.pick(&EXTREME),
                _ => r.f32_unit() * 0.1,
            };
            Case::new(op, vec![img(r)], vec![bits(s), r.next_u64()])
        }
        "quantize" | "screenshot" => Case::new(op, vec![img(r)], vec![]),
        "shrink" => {
            let long = r.range(0, 2 * side);
            Case::new(op, vec![img(r)], vec![long])
        }
        "print_photo" => {
            let i = img(r);
            Case::new(op, vec![i], photo_args(r, side as f32 * 1.5))
        }
        "suite" => Case::new(op, vec![img(r)], vec![r.below(8)]),
        "math" => {
            let which = r.below(MATH.len() as u64);
            let round = r.next_u64();
            let (xs, ys) = math_lists(r, which, 200, round);
            Case::new(op, vec![xs, ys], vec![which])
        }
        _ => unreachable!("{op}"),
    }
}

/// `n` random cases. The generated pictures and the damages come up most,
/// the tables of names least; one in twelve is large enough to run on
/// threads, one in thirty has an argument damaged.
pub fn random_cases(seed: u64, n: usize) -> Vec<Case> {
    const TURN: [&str; 20] = [
        "gallery", "render", "render", "render", "render", "render", "render", "render", "jpeg", "jpeg",
        "noise", "quantize", "shrink", "shrink", "print_photo", "print_photo", "print_photo", "math",
        "names", "whole",
    ];
    const NAMES: [&str; 6] = ["info", "style_of", "variant_of", "name_of", "style_name", "suite_name"];
    let mut r = Rng::new(seed);
    (0..n)
        .map(|i| {
            let side = if r.chance(1, 12) { 480 } else { 110 };
            let op = match TURN[i % TURN.len()] {
                "names" => *r.pick(&NAMES),
                // A megapixel or more each, whatever goes in.
                "whole" => *r.pick(&["screenshot", "suite"]),
                op => op,
            };
            let mut c = random_case(&mut r, op, side);
            if r.chance(1, 30) {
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

/// How many cases vectors/picture_gallery.before.bin has.
pub const BEFORE: usize = 2447;

/// The cases of the vectors file: about those of picture_gallery.before.bin
/// (what changed is what these generators now ask), then the hardening's.
pub fn vector_cases() -> Vec<Case> {
    let r = &mut Rng::new(0x6761_6C6C_6572_7931);
    let mut v = vec![Case::new("info", vec![], vec![])];
    for i in (0..50).chain([1000, u64::MAX]) {
        for op in ["style_of", "variant_of", "name_of"] {
            v.push(Case::new(op, vec![], vec![i]));
        }
    }
    for i in 0..13 {
        v.push(Case::new("style_name", vec![], vec![i]));
    }
    for i in 0..9 {
        v.push(Case::new("suite_name", vec![], vec![i]));
    }
    v.push(Case::new("style_name", vec![], vec![u64::MAX]));
    v.push(Case::new("suite_name", vec![], vec![u64::MAX]));

    // Every gallery picture: the smallest, narrow, flat, small, and big
    // enough for threads.
    let sizes = [(1, 1), (1, 2), (2, 1), (2, 2), (1, 40), (40, 1), (3, 5), (17, 9), (48, 64), (96, 60), (320, 240)];
    for i in 0..48 {
        for (w, h) in sizes {
            v.push(Case::new("gallery", vec![], vec![i, w, h]));
        }
    }
    // Every scene and variant from seeds that are not the gallery's.
    for style in 0..12 {
        for variant in 0..5 {
            for seed in [0, 1, u64::MAX, r.next_u64(), r.next_u64()] {
                let (w, h) = (r.range(2, 90), r.range(2, 90));
                v.push(Case::new("render", vec![], vec![style, variant, seed, w, h]));
            }
        }
    }
    for (style, variant, w, h) in [(0, u64::MAX, 30, 20), (3, 7, 20, 30), (12, 0, 4, 4), (u64::MAX, 0, 4, 4)] {
        v.push(Case::new("render", vec![], vec![style, variant, 5, w, h]));
    }
    for (w, h) in [(0, 0), (0, 4), (4, 0), (8193, 1), (1, 8193), (8192, 2049), (u64::MAX, u64::MAX)] {
        v.push(Case::new("gallery", vec![], vec![1, w, h]));
        v.push(Case::new("render", vec![], vec![1, 1, 1, w, h]));
    }
    v.push(Case::new("gallery", vec![], vec![48, 9, 9]));
    v.push(Case::new("gallery", vec![], vec![u32::MAX as u64, 9, 9]));
    v.push(Case::new("gallery", vec![], vec![1 << 32, 9, 9]));

    for kind in KINDS {
        for (w, h) in [(1, 1), (1, 7), (9, 1), (2, 2), (8, 8), (16, 24), (13, 40), (33, 17)] {
            let img = image(r, kind, w, h);
            for q in [0, 1, 25, 49, 50, 60, 70, 85, 99, 100, 101, u32::MAX as u64] {
                v.push(Case::new("jpeg", vec![img.clone()], vec![q]));
            }
            for s in [0.0, 0.01, 0.02, 0.5, -0.0, -1.0, f32::MAX, f32::INFINITY, f32::NAN] {
                v.push(Case::new("noise", vec![img.clone()], vec![bits(s), r.next_u64()]));
            }
            v.push(Case::new("quantize", vec![img.clone()], vec![]));
            for long in [0, 1, 2, 9, 40, 41, 100] {
                v.push(Case::new("shrink", vec![img.clone()], vec![long]));
            }
            for _ in 0..3 {
                v.push(Case::new("print_photo", vec![img.clone()], photo_args(r, 80.0)));
            }
        }
    }
    let img = image(r, Kind::Picture, 90, 70);
    // tests.rs's photos and the suite's, on a small picture; the ends.
    let photos = [
        (0, 700.0, 0.15, 5.0, 1),
        (0, 1100.0, 0.3, 8.0, 7),
        (0, 1.0, 0.0, 0.0, 0),
        (1, 1.0, 1.0, 45.0, 0),
        (0, 1.4, -1.0, -45.0, 3),
        (1, 200.0, 1.0, 90.0, u64::MAX),
        (1, 200.0, -1.0, 180.0, 5),
        (0, 200.0, 0.2, f32::NAN, 5),
        (0, 0.99, 0.2, 4.0, 1),
        (0, 0.0, 0.2, 4.0, 1),
        (0, f32::NAN, 0.2, 4.0, 1),
        (0, 8192.5, 0.2, 4.0, 1),
        (0, 200.0, 1.01, 4.0, 1),
        (0, 200.0, f32::NAN, 4.0, 1),
        (2, 200.0, 0.2, 4.0, 1),
    ];
    for (printer, span, tilt, rot, seed) in photos {
        let n = vec![printer, bits(span), bits(tilt), bits(rot), seed];
        v.push(Case::new("print_photo", vec![img.clone()], n));
    }
    for i in 0..9 {
        v.push(Case::new("suite", vec![img.clone()], vec![i]));
    }
    v.push(Case::new("suite", vec![image(r, Kind::Extreme, 40, 90)], vec![3]));
    v.push(Case::new("suite", vec![image(r, Kind::Noise, 300, 2)], vec![6]));
    for (w, h) in [(90, 70), (40, 200), (2, 2), (1, 5), (5, 1), (2341, 2), (4681, 2), (4680, 2)] {
        v.push(Case::new("screenshot", vec![image(r, Kind::Picture, w, h)], vec![]));
    }
    v.push(Case::new("suite", vec![image(r, Kind::Flat, 4681, 2)], vec![0]));
    v.push(Case::new("suite", vec![image(r, Kind::Flat, 1, 2)], vec![0]));

    for which in 0..20 {
        for round in 0..2 {
            let (xs, ys) = math_lists(r, which, 150, round);
            v.push(Case::new("math", vec![xs, ys], vec![which]));
        }
    }
    v.push(Case::new("math", vec![vec![], vec![]], vec![0]));
    v.push(Case::new("math", vec![vec![0; 4], vec![0; 8]], vec![0]));
    v.push(Case::new("math", vec![vec![0; 6], vec![0; 6]], vec![0]));
    v.push(Case::new("math", vec![vec![0; 4], vec![0; 4]], vec![6]));
    v.push(Case::new("math", vec![vec![0; 4], vec![65, 0, 0, 0]], vec![5]));

    // Malformed images, empty ones, numbers out of range.
    let img = image(r, Kind::Noise, 4, 4);
    let huge = [16385u32, 0].iter().flat_map(|x| x.to_le_bytes()).collect::<Vec<u8>>();
    let photo = [0, bits(20.0), bits(0.2), bits(4.0), 1].to_vec();
    let (none, wide) = (image(r, Kind::Flat, 0, 0), image(r, Kind::Flat, 7, 0));
    for bad in [vec![], img[..7].to_vec(), img[..70].to_vec(), [&img[..], &[0]].concat(), huge, none, wide] {
        v.push(Case::new("jpeg", vec![bad.clone()], vec![60]));
        v.push(Case::new("noise", vec![bad.clone()], vec![bits(0.1), 1]));
        v.push(Case::new("quantize", vec![bad.clone()], vec![]));
        v.push(Case::new("shrink", vec![bad.clone()], vec![3]));
        v.push(Case::new("screenshot", vec![bad.clone()], vec![]));
        v.push(Case::new("print_photo", vec![bad.clone()], photo.clone()));
        v.push(Case::new("suite", vec![bad], vec![0]));
    }
    v.push(Case::new("jpeg", vec![img.clone()], vec![1 << 32]));
    v.push(Case::new("noise", vec![img.clone()], vec![1 << 32, 0]));
    v.push(Case::new("shrink", vec![img.clone()], vec![16385]));
    v.push(Case::new("shrink", vec![img.clone()], vec![16384]));
    for i in 1..4 {
        let mut n = photo.clone();
        n[i] |= 1 << 32;
        v.push(Case::new("print_photo", vec![img.clone()], n));
    }

    // Hardening. Pictures of no size, and any index.
    for i in 0..48 {
        for (w, h) in [(0, 0), (0, 4), (4, 0)] {
            v.push(Case::new("gallery", vec![], vec![i, w, h]));
        }
        v.push(Case::new("gallery", vec![], vec![i, 160, 120]));
    }
    for i in [48, 95, (1 << 32) + 5, u64::MAX, u64::MAX - 0x5eed_1000, u64::MAX - 7] {
        v.push(Case::new("gallery", vec![], vec![i, 40, 30]));
    }
    // Pictures one pixel wide or high, or of none; very wide and high ones.
    for (w, h) in [(1, 9), (9, 1), (1, 1), (0, 0), (0, 7), (7, 0), (4680, 2), (4681, 2), (16384, 1), (1, 16384)] {
        let img = image(r, Kind::Picture, w, h);
        for long in [0, 1, 5, 40] {
            v.push(Case::new("shrink", vec![img.clone()], vec![long]));
        }
        v.push(Case::new("screenshot", vec![img.clone()], vec![]));
        for printer in 0..2 {
            let n = vec![printer, bits(30.0), bits(0.2), bits(4.0), 1];
            v.push(Case::new("print_photo", vec![img.clone()], n));
        }
        for i in 0..5 {
            v.push(Case::new("suite", vec![img.clone()], vec![i]));
        }
    }
    v.push(Case::new("suite", vec![image(r, Kind::Picture, 1, 9)], vec![7]));
    // Photos from no distance, or of a print past its horizon.
    let img = image(r, Kind::Picture, 9, 9);
    for span in WILD {
        for tilt in [0.2, 2.0, -9.0, f32::INFINITY, f32::NAN] {
            let n = vec![1, bits(span), bits(tilt), bits(4.0), 1];
            v.push(Case::new("print_photo", vec![img.clone()], n));
        }
    }
    for tilt in [2.0, 2.5, 4.0, 5.0, 8.0, 10.0, -10.0, f32::NEG_INFINITY] {
        for span in [10.0, 20.0, 64.0, 100.0] {
            let n = vec![1, bits(span), bits(tilt), bits(0.0), 1];
            v.push(Case::new("print_photo", vec![img.clone()], n));
        }
    }
    v.push(Case::new("math", vec![vec![0; 4], vec![0; 4]], vec![20]));
    debug_assert!(OPS.iter().all(|op| v.iter().any(|c| c.name() == *op)));
    v
}
