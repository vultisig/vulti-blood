//! Inputs: the fixed cases of the vectors file, and random ones. Pictures,
//! damage and the inputs of each stage come from the reference. Keys are
//! made up.

use crate::api::{Case, Direct, Seam};
use crate::picture::hidden::attack::{self, Printer};
use crate::picture::hidden::gallery;
use crate::picture::hidden::image::Gray;
use crate::picture::hidden::{self, Params, Strength, BOOST, DEFAULT};
use vb_kit::{Frame, Rng};

pub type Named = (String, Case);

pub const SMALL: Params = Params { cells: 32, cell_px: 4.0, pilot: 0.3 };

pub fn bits(x: f32) -> u64 {
    x.to_bits() as u64
}

pub fn f32s(v: &[f32]) -> Vec<u8> {
    v.iter().flat_map(|x| x.to_bits().to_le_bytes()).collect()
}

pub fn image(g: &Gray) -> Vec<u8> {
    let mut f = Frame::new();
    f.u32(g.w as u32).u32(g.h as u32).raw(&f32s(&g.px));
    f.into_vec()
}

pub fn params(p: &Params) -> Vec<u8> {
    let mut f = Frame::new();
    f.u32(p.cells as u32).f32(p.cell_px).f32(p.pilot);
    f.into_vec()
}

pub fn strength(s: &Strength) -> Vec<u8> {
    f32s(&[s.floor, s.gain, s.ceil, s.contrast, s.mottle])
}

pub fn key(seed: u64) -> [u8; 16] {
    Rng::new(seed ^ 0x6b65_795f).bytes(16).try_into().unwrap()
}

/// What a picture is made of.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    /// The stand-in photo of the reference's tests.rs, near enough.
    Photo,
    Flat,
    Black,
    White,
    Noise,
    Gradient,
    /// Fine repeating lines, which clash with the tile.
    Lines,
    /// Noise with noise in the alpha channel too.
    Alpha,
    Gallery(usize),
}

pub fn picture(kind: Kind, w: usize, h: usize, seed: u64) -> Vec<u8> {
    if let Kind::Gallery(i) = kind {
        return gallery::gallery(i, w, h);
    }
    let mut r = Rng::new(seed);
    let blobs: Vec<[f32; 4]> = (0..12)
        .map(|_| {
            let s = r.f32_unit() * w as f32 / 4.0 + 20.0;
            [r.f32_unit() * w as f32, r.f32_unit() * h as f32, s, r.f32_unit() - 0.5]
        })
        .collect();
    let base = [r.next_u64() as u8, r.next_u64() as u8, r.next_u64() as u8];
    let mut out = Vec::with_capacity(4 * w * h);
    for y in 0..h {
        for x in 0..w {
            let (xf, yf) = (x as f32, y as f32);
            let px = match kind {
                Kind::Photo => {
                    let mut v = 0.3 + 0.4 * yf / h as f32;
                    for [bx, by, s, a] in &blobs {
                        let d = ((xf - bx) * (xf - bx) + (yf - by) * (yf - by)).sqrt();
                        v += a * 0.5 * (1.0 - (d / s).min(1.0));
                    }
                    if yf > h as f32 * 0.35 {
                        v += 0.05 * (r.f32_unit() - 0.5);
                    }
                    let v = v.clamp(0.0, 1.0);
                    [(v * 230.0) as u8, (v * 255.0) as u8, (v * 200.0 + 30.0) as u8, 255]
                }
                Kind::Flat => [base[0], base[1], base[2], 255],
                Kind::Black => [0, 0, 0, 255],
                Kind::White => [255, 255, 255, 255],
                Kind::Noise => [r.next_u64() as u8, r.next_u64() as u8, r.next_u64() as u8, 255],
                Kind::Gradient => [(x * 255 / w) as u8, (y * 255 / h) as u8, 128, 255],
                Kind::Lines => {
                    let v = if (x + y / 3) % 7 < 3 { 30 } else { 5 };
                    [v, v, v + 10, 255]
                }
                Kind::Alpha => (r.next_u64() as u32).to_le_bytes(),
                Kind::Gallery(_) => unreachable!(),
            };
            out.extend_from_slice(&px);
        }
    }
    out
}

fn embed_case(rgba: &[u8], w: usize, h: usize, k: &[u8; 16], p: &Params, s: &Strength, scramble: u64) -> Case {
    Case::new(
        "embed",
        vec![rgba.to_vec(), k.to_vec(), params(p), strength(s)],
        vec![w as u64, h as u64, scramble],
    )
}

pub fn hide_case(kind: Kind, w: usize, h: usize, seed: u64) -> Case {
    Case::new("hide", vec![picture(kind, w, h, seed), key(400 + seed).to_vec()], vec![w as u64, h as u64])
}

fn read_case(g: &Gray, p: &Params) -> Case {
    Case::new("read_gray", vec![image(g), params(p)], vec![])
}

/// The picture as read_gray works on it.
fn as_read(g: &Gray) -> Gray {
    if g.w.max(g.h) > 2048 { attack::shrink(g, 2048) } else { g.clone() }
}

fn parsed(b: &[u8]) -> Vec<f32> {
    b.chunks_exact(4).map(|c| f32::from_bits(u32::from_le_bytes(c.try_into().unwrap()))).collect()
}

/// Every stage of reading `g`: the autocorrelation, the lattices, then for
/// the first `lats` of them the ways round, and for the best way the grown
/// maps, the soft bits and what they decode to, on each of the five maps
/// try_lattice tries. Each stage's input is the reference's answer to the
/// one before.
pub fn stages(name: &str, g: &Gray, cells: usize, lats: usize, out: &mut Vec<Named>) {
    let y = as_read(g);
    let n = cells as u64;
    let img = image(&y);
    if y.w.max(y.h) <= 1024 {
        out.push((format!("{name}/autocorr"), Case::new("autocorr", vec![img.clone()], vec![n])));
    }
    let case = Case::new("lattices", vec![img.clone()], vec![n]);
    let found = Direct.run(&case);
    out.push((format!("{name}/lattices"), case));
    let Some(b) = found.bytes() else { return };
    let found = parsed(&b[4..]);
    for (i, l) in found.chunks_exact(4).take(lats).enumerate() {
        let case = Case::new("orient", vec![img.clone(), f32s(l)], vec![n]);
        let ways = Direct.run(&case);
        out.push((format!("{name}/{i}/orient"), case));
        let Some(b) = ways.bytes().filter(|b| b.len() > 8) else { continue };
        let cp = f32::from_bits(u32::from_le_bytes(b[..4].try_into().unwrap()));
        let c = parsed(&b[8..36]);
        let at = |k: usize| {
            [y.w, y.h][k] as f32 / 2.0 + c[5] * c[1 + k] + c[6] * c[3 + k]
        };
        let start = f32s(&[at(0), at(1), c[1], c[2], c[3], c[4]]);
        for t in 1..=2 {
            let s = vec![img.clone(), start.clone()];
            out.push((format!("{name}/{i}/grow{t}"), Case::new("grow", s, vec![n, bits(cp), t])));
        }
        for (t, weighted) in [(1, 1), (1, 0), (2, 1), (2, 0), (0, 0)] {
            for op in ["soft", "decode"] {
                let s = vec![img.clone(), start.clone()];
                let case = Case::new(op, s, vec![n, bits(cp), t, weighted]);
                out.push((format!("{name}/{i}/{op}{t}{weighted}"), case));
            }
        }
    }
}

fn transposed(g: &Gray) -> Gray {
    let mut t = Gray::new(g.h, g.w, 0.0);
    for y in 0..g.h {
        for x in 0..g.w {
            t.px[x * g.h + y] = g.get(x, y);
        }
    }
    t
}

/// `suite()` with its photo sizes scaled by `by`, for a small picture.
fn small_suite(g: &Gray, by: f32) -> Vec<(&'static str, Gray)> {
    let photo = |printer, span: f32, tilt, rot, seed| attack::print_photo(g, printer, span * by, tilt, rot, seed);
    vec![
        ("png", attack::quantize(g)),
        ("jpeg60", attack::jpeg(g, 60)),
        ("screenshot", attack::screenshot(g)),
        ("shot-shared", { let s = attack::screenshot(g); attack::jpeg(&attack::shrink(&s, s.h * 3 / 4), 70) }),
        ("shrunk", attack::jpeg(&attack::shrink(g, (800.0 * by) as usize), 70)),
        ("inkjet", photo(Printer::Inkjet, 1800.0, 0.2, 4.0, 1)),
        ("laser", photo(Printer::Laser, 1800.0, 0.2, -3.0, 2)),
        ("inkjet-far", photo(Printer::Inkjet, 1100.0, 0.3, 8.0, 3)),
    ]
}

/// Numbers that a rounding or a conversion could get wrong.
fn edge_floats() -> Vec<f32> {
    let mut v = vec![0.0, 0.25, 0.49999997, 0.5, 0.50000006, 1.0, 1.5, 2.5, 3.5, 254.5, 255.0, 255.5, 256.0, 8388607.5, 8388608.0, 8388609.0, 16777216.0, 1e10, 9.2233715e18, 9.223372e18, 1.8446744e19, 1e30, f32::MAX, f32::MIN_POSITIVE, 1e-45, f32::INFINITY, f32::NAN];
    v.extend(v.clone().iter().map(|x| -x));
    v
}

fn u64s(v: impl IntoIterator<Item = u64>) -> Vec<u8> {
    v.into_iter().flat_map(|x| x.to_le_bytes()).collect()
}

/// `n` arguments for each arithmetic function, edges first.
pub fn math_cases(r: &mut Rng, n: usize) -> Vec<Named> {
    let e = edge_floats();
    let mut out = Vec::new();
    for f in 0..17u64 {
        let mut xs: Vec<u64> = match f {
            0..=6 | 14 => e.iter().map(|x| bits(*x)).collect(),
            7 => vec![0, 1, u64::MAX, i64::MIN as u64, i64::MAX as u64, 16777217, 33554435],
            10..=12 => e.iter().flat_map(|a| e.iter().map(move |b| bits(*a) | bits(*b) << 32)).collect(),
            _ => e.iter().map(|x| (*x as f64).to_bits()).collect(),
        };
        for _ in 0..n {
            let q = r.next_u64();
            xs.push(match f {
                0..=6 if q & 1 == 1 => bits((r.f32_unit() - 0.5) * 4096.0),
                0..=6 => q >> 32,
                14 => bits(-(r.f32_unit() * r.f32_unit()) * 90.0),
                15 | 16 => (-std::f64::consts::PI * r.f32_unit() as f64).to_bits(),
                _ => q,
            });
        }
        if xs.len() % 2 == 1 {
            xs.push(0);
        }
        out.push((format!("math/{f}"), Case::new("math", vec![u64s(xs)], vec![f])));
    }
    out
}

/// A random plausible homography problem: points of a perspective map, some
/// off it, one time in eight all in a line.
fn homog_case(r: &mut Rng) -> Case {
    let n = r.range(1, 60) as usize;
    let line = r.chance(1, 8);
    let c: Vec<f32> = (0..8).map(|_| r.f32_unit() - 0.5).collect();
    let mut pts = Vec::new();
    for _ in 0..n {
        let u = (r.below(400) as f32 - 200.0).round();
        let v = if line { 2.0 * u } else { r.below(400) as f32 - 200.0 };
        let d = 1.0 + (c[6] * u + c[7] * v) / 1000.0;
        let miss = if r.chance(1, 6) { 40.0 * (r.f32_unit() - 0.5) } else { r.f32_unit() };
        let x = (500.0 + (4.0 + c[0]) * u + c[1] * v) / d + miss;
        let y = (400.0 + c[2] * u + (4.0 + c[3]) * v) / d - miss;
        pts.extend([u, v, x, y, 5.5 + 20.0 * r.f32_unit()]);
    }
    if r.chance(1, 10) {
        // all one point
        let p = pts[..5].to_vec();
        pts.chunks_exact_mut(5).for_each(|c| c.copy_from_slice(&p));
    }
    let probes: Vec<f32> = (0..16).map(|_| (r.f32_unit() - 0.5) * 1000.0).collect();
    Case::new("homog", vec![f32s(&pts), f32s(&probes)], vec![bits(r.f32_unit() * 12.0)])
}

fn affine(r: &mut Rng, w: usize, h: usize) -> [f32; 6] {
    let (a, s) = (r.f32_unit() * std::f32::consts::TAU, 1.0 + 7.0 * r.f32_unit());
    let (sn, cs) = a.sin_cos();
    let q = 1.0 + 0.2 * (r.f32_unit() - 0.5);
    [w as f32 * r.f32_unit(), h as f32 * r.f32_unit(), s * cs, s * sn, -s * q * sn, s * q * cs]
}

fn noise_image(r: &mut Rng, w: usize, h: usize) -> Gray {
    let mut g = Gray::new(w, h, 0.0);
    g.px.iter_mut().for_each(|p| *p = 6.0 * r.f32_unit() - 3.0);
    g
}

fn weights(r: &mut Rng) -> Vec<u8> {
    let (cols, rows) = (r.range(1, 12), r.range(1, 12));
    let mut f = Frame::new();
    f.u64(r.below(64).wrapping_sub(32)).u64(r.below(64).wrapping_sub(32)).u64(16 << r.below(2)).u64(cols).u64(rows);
    for _ in 0..cols * rows {
        f.f32(if r.chance(1, 4) { 0.0 } else { r.f32_unit() * 9.0 });
    }
    f.into_vec()
}

/// The small pieces, on random numbers.
pub fn pieces(r: &mut Rng) -> Vec<Case> {
    let mut out = Vec::new();
    let n = *r.pick(&[8u64, 16, 32, 32, 64]);
    let (w, h) = (r.range(2, 200) as usize, r.range(2, 200) as usize);
    let a = affine(r, w, h);
    out.push(Case::new("range", vec![f32s(&a)], vec![w as u64, h as u64, r.below(4)]));
    out.push(homog_case(r));
    // fold: on the affine map, or on a homography near it
    let img = image(&noise_image(r, w, h));
    let range = {
        let c = crate::picture::hidden::probe::reading::range(a, w, h, 2);
        u64s(c.iter().map(|x| *x as u64))
    };
    let off = f32s(&[r.f32_unit() - 0.5, r.f32_unit() - 0.5]);
    let trust = if r.chance(1, 2) { weights(r) } else { vec![] };
    let map = if r.chance(1, 2) {
        f32s(&a)
    } else {
        let p = (r.f32_unit() as f64 - 0.5) * 0.3;
        let s = 100.0;
        let mut x = vec![a[2] as f64, a[4] as f64, 0.01, a[3] as f64, a[5] as f64, -0.02, p, -p / 2.0];
        x.extend([3.0, -2.0, s, a[0] as f64, a[1] as f64, s]);
        x.iter().flat_map(|v| v.to_bits().to_le_bytes()).collect()
    };
    out.push(Case::new("fold", vec![img, map, range, off, trust], vec![n]));
    // locate and equalize: the pilot moved, under noise
    let (_, _, pilot) = crate::picture::hidden::probe::layout(n as usize);
    let (du, dv, amp) = (r.below(n), r.below(n), r.f32_unit() * 2.0);
    let len = (n * n) as usize;
    let mut f: Vec<f32> = (0..len)
        .map(|i| {
            let (u, v) = (i as u64 % n, i as u64 / n);
            let j = ((v + n - dv) % n * n + (u + n - du) % n) as usize;
            0.3 * pilot[j] + amp * (r.f32_unit() - 0.5)
        })
        .collect();
    if r.chance(1, 12) {
        f.iter_mut().for_each(|x| *x = 0.0);
    }
    let win = *r.pick(&[1 << 32, 0, 1, 2, 4, 64]);
    out.push(Case::new("locate", vec![f32s(&f), f32s(&pilot)], vec![n, win]));
    out.push(Case::new("equalize", vec![f32s(&f), f32s(&pilot)], vec![n]));
    // the format
    let k = r.bytes(16);
    let s = r.below(4);
    out.push(Case::new("format", vec![k.clone()], vec![s]));
    let mut m = crate::picture::hidden::probe::message_bits(&k.clone().try_into().unwrap());
    if r.chance(1, 2) {
        m[r.below(160) as usize] ^= 1;
    }
    out.push(Case::new("key_of", vec![m], vec![]));
    let p = Params { cells: n as usize, cell_px: 4.0, pilot: r.f32_unit() };
    out.push(Case::new("tile", vec![k, params(&p)], vec![s]));
    out
}

/// A picture with random contents, size, key, strength and damage: embed,
/// read, and the stages of its first two lattices.
pub fn random_picture(r: &mut Rng) -> Vec<Named> {
    let kinds = [
        Kind::Photo, Kind::Photo, Kind::Flat, Kind::Noise, Kind::Gradient, Kind::Lines, Kind::Alpha,
        Kind::Gallery(r.below(48) as usize), Kind::Gallery(r.below(48) as usize),
    ];
    let kind = *r.pick(&kinds);
    let (w, h) = (r.range(200, 640) as usize, r.range(200, 640) as usize);
    let p = Params {
        cells: *r.pick(&[32, 32, 32, 32, 16, 64]),
        cell_px: *r.pick(&[3.0, 4.0, 4.0, 5.5]),
        pilot: *r.pick(&[0.3, 0.3, 0.5]),
    };
    let (step, scramble) = (r.below(8), r.below(4));
    let k: [u8; 16] = r.bytes(16).try_into().unwrap();
    let src = picture(kind, w, h, r.next_u64());
    let case = embed_case(&src, w, h, &k, &p, &BOOST[step as usize], scramble);
    let marked = Direct.run(&case).into_bytes().expect("embeds");
    let mut g = Gray::from_rgba(if r.chance(1, 12) { &src } else { &marked }, w, h);
    let mut did = String::new();
    for _ in 0..r.below(3) {
        let what = r.below(9);
        did += &format!("+{what}");
        g = match what {
            0 | 1 => attack::jpeg(&g, 40 + r.below(55) as u32),
            2 => attack::noise(&g, 0.03 * r.f32_unit(), r.next_u64()),
            3 => attack::shrink(&g, (g.w.max(g.h) as f32 * (0.6 + 0.8 * r.f32_unit())) as usize),
            4 => {
                let (cw, ch) = (g.w - r.below(g.w as u64 / 4) as usize, g.h - r.below(g.h as u64 / 4) as usize);
                g.crop(r.below((g.w - cw) as u64 + 1) as usize, r.below((g.h - ch) as u64 + 1) as usize, cw, ch)
            }
            5 => transposed(&g),
            6 => {
                let printer = if r.chance(1, 2) { Printer::Inkjet } else { Printer::Laser };
                let long = g.w.max(g.h) as f32;
                attack::print_photo(&g, printer, long * (0.9 + 0.4 * r.f32_unit()), 0.3 * r.f32_unit(), 16.0 * (r.f32_unit() - 0.5), r.next_u64())
            }
            7 => {
                // stretched one way, about as far as a lattice may be
                let by = *r.pick(&[1.1f32, 1.18, 1.22, 1.24, 1.26, 1.3]);
                let (w, h) = (g.w, g.h);
                if r.chance(1, 2) { g.resize((w as f32 * by) as usize, h) } else { g.resize(w, (h as f32 * by) as usize) }
            }
            _ => attack::quantize(&g),
        };
    }
    let name = format!("{kind:?}-{w}x{h}-n{}-s{step}.{scramble}{did}", p.cells);
    let mut out = vec![(format!("{name}/embed"), case)];
    if did.is_empty() {
        out.push((format!("{name}/read"), Case::new("read", vec![marked, params(&p)], vec![w as u64, h as u64])));
    }
    out.push((format!("{name}/read_gray"), read_case(&g, &p)));
    stages(&name, &g, p.cells, 2, &mut out);
    out
}

/// The fixed cases.
pub fn vector_cases() -> Vec<Named> {
    let r = &mut Rng::new(0x9E1C);
    let mut v: Vec<Named> = Vec::new();
    let add = |v: &mut Vec<Named>, name: String, c: Case| v.push((name, c));

    // The format and the pieces.
    add(&mut v, "constants".into(), Case::new("constants", vec![], vec![]));
    for n in [8, 16, 32, 64, 128, 0, 1, 4, 24, 256, u64::MAX] {
        add(&mut v, format!("layout/{n}"), Case::new("layout", vec![], vec![n]));
    }
    v.extend(math_cases(r, 300));
    for i in 0..30 {
        for c in pieces(r) {
            add(&mut v, format!("piece/{i}"), c);
        }
    }

    // Embedding: sizes, kinds, strengths, scrambles, geometries.
    let kinds = [Kind::Photo, Kind::Flat, Kind::Black, Kind::White, Kind::Noise, Kind::Gradient, Kind::Lines, Kind::Alpha, Kind::Gallery(1)];
    for (w, h) in [(1, 1), (1, 9), (9, 1), (2, 3), (16, 16), (97, 41), (33, 200)] {
        for (i, kind) in kinds.into_iter().enumerate() {
            if matches!(kind, Kind::Gallery(_)) && w.min(h) < 16 {
                continue;
            }
            let (s, p) = (&BOOST[(i + w) % 8], if i % 2 == 0 { SMALL } else { DEFAULT });
            let c = embed_case(&picture(kind, w, h, i as u64), w, h, &key(i as u64), &p, s, i as u64 % 4);
            add(&mut v, format!("embed/{kind:?}-{w}x{h}"), c);
        }
    }
    for (step, s) in BOOST.iter().enumerate() {
        let c = embed_case(&picture(Kind::Photo, 300, 220, 3), 300, 220, &key(9), &SMALL, s, step as u64 % 4);
        add(&mut v, format!("embed/step{step}"), c);
    }
    let odd = Strength { floor: -0.1, gain: 4.0, ceil: 4.0, contrast: 4.0, mottle: 4.0 };
    let c = embed_case(&picture(Kind::Noise, 60, 50, 3), 60, 50, &key(9), &SMALL, &odd, 1);
    add(&mut v, "embed/odd-strength".into(), c);

    // Reading what tests.rs reads, at its sizes, with every stage.
    let marked = |kind, w: usize, h: usize, seed, k: u64, p: &Params, step: usize, scramble| {
        let src = picture(kind, w, h, seed);
        Gray::from_rgba(&hidden::embed_scrambled(&src, w, h, &key(k), p, &BOOST[step], scramble), w, h)
    };
    let mut reads: Vec<(String, Gray, Params, usize)> = Vec::new();
    let g = marked(Kind::Photo, 640, 512, 9, 1, &SMALL, 1, 0);
    reads.push(("clean".into(), g.clone(), SMALL, 2));
    reads.push(("jpeg60".into(), attack::jpeg(&g, 60), SMALL, 1));
    reads.push(("jpeg5".into(), attack::jpeg(&g, 5), SMALL, 1));
    reads.push(("noisy".into(), attack::noise(&g, 0.1, 4), SMALL, 1));
    let g = marked(Kind::Photo, 640, 512, 4, 2, &SMALL, 2, 0);
    reads.push(("crop-shrunk".into(), g.crop(37, 21, 560, 470).resize(448, 376), SMALL, 1));
    reads.push(("transposed".into(), transposed(&g), SMALL, 1));
    reads.push(("tiny-crop".into(), g.crop(100, 100, 130, 110), SMALL, 1));
    let g = marked(Kind::Photo, 640, 640, 5, 3, &SMALL, 3, 0);
    for (name, d) in small_suite(&g, 0.4) {
        reads.push((format!("suite-{name}"), d, SMALL, 1));
    }
    reads.push(("print".into(), attack::print_photo(&g, Printer::Inkjet, 700.0, 0.15, 5.0, 1), SMALL, 2));
    reads.push(("print-lost".into(), attack::print_photo(&g, Printer::Laser, 330.0, 0.5, 20.0, 1), SMALL, 1));
    for s in 0..4 {
        let g = marked(Kind::Gallery(1), 640, 512, 0, 70 + s, &SMALL, 1, s as usize);
        reads.push((format!("scramble{s}"), attack::jpeg(&g, 60), SMALL, 1));
    }
    for i in 0..gallery::STYLES.len() {
        let g = marked(Kind::Gallery(i), 480, 400, 0, 50 + i as u64, &SMALL, 1, 0);
        reads.push((format!("style{i}"), attack::jpeg(&g, 60), SMALL, 0));
    }
    let wide = Params { cells: 64, cell_px: 6.0, pilot: 0.3 };
    reads.push(("n64".into(), marked(Kind::Photo, 1500, 1000, 7, 8, &wide, 2, 2), wide, 1));
    reads.push(("n16".into(), marked(Kind::Photo, 300, 260, 7, 8, &Params { cells: 16, ..SMALL }, 4, 0), Params { cells: 16, ..SMALL }, 1));
    // No key; nothing at all; too small; long and thin.
    for (i, kind) in kinds.into_iter().enumerate() {
        let g = Gray::from_rgba(&picture(kind, 512, 400, i as u64), 512, 400);
        reads.push((format!("no-key-{kind:?}"), g, SMALL, 1));
    }
    for (w, h) in [(2, 2), (2, 700), (16, 16), (101, 300), (103, 300), (104, 104), (150, 2600), (3000, 40)] {
        let g = Gray::from_rgba(&picture(Kind::Photo, w, h, 1), w, h);
        reads.push((format!("size-{w}x{h}"), g, SMALL, 1));
    }
    for (name, g, p, lats) in &reads {
        add(&mut v, format!("read/{name}"), read_case(g, p));
        if *lats > 0 {
            stages(&format!("read/{name}"), g, p.cells, *lats, &mut v);
        }
    }

    // Nothing in the picture: every fine offset scores the same, and the
    // first must win.
    for (name, px) in [("zero", 0.0f32), ("grey", 0.5)] {
        let g = Gray::new(200, 180, px);
        let at = f32s(&[100.0, 90.0, 4.0, 0.0, 0.0, 4.0]);
        for (t, w) in [(0, 0), (1, 0), (1, 1), (2, 1)] {
            for op in ["soft", "decode"] {
                let s = vec![image(&g), at.clone()];
                add(&mut v, format!("tie/{name}-{op}{t}{w}"), Case::new(op, s, vec![32, bits(4.0), t, w]));
            }
        }
    }
    // Stretched one way, up to and past what a lattice may be.
    let g = marked(Kind::Photo, 512, 480, 4, 2, &SMALL, 3, 0);
    for by in [1.1f32, 1.2, 1.22, 1.24, 1.26, 1.3] {
        let g = g.resize((512.0 * by) as usize, 480);
        add(&mut v, format!("read/stretch{by}"), read_case(&g, &SMALL));
        stages(&format!("read/stretch{by}"), &g, 32, 1, &mut v);
    }

    // From RGBA: with a key, without, and with an alpha channel.
    for (name, kind, mark) in [("marked", Kind::Photo, true), ("alpha", Kind::Alpha, true), ("plain", Kind::Photo, false)] {
        let (w, h) = (400usize, 360usize);
        let src = picture(kind, w, h, 21);
        let px = if mark { hidden::embed_scrambled(&src, w, h, &key(21), &SMALL, &BOOST[2], 3) } else { src };
        let size = vec![w as u64, h as u64];
        add(&mut v, format!("rgba/{name}"), Case::new("read", vec![px, params(&SMALL)], size));
    }

    // As the app does it: scaled to 2048, then each damage of the suite.
    let (w, h) = (900, 600);
    let src = picture(Kind::Gallery(1), w, h, 0);
    add(&mut v, "app/to_side".into(), Case::new("to_side", vec![src.clone()], vec![w as u64, h as u64]));
    add(&mut v, "app/no-key".into(), Case::new("find", vec![src.clone()], vec![w as u64, h as u64]));
    let (big, bw, bh) = hidden::probe::to_side(&src, w, h);
    let c = embed_case(&big, bw, bh, &key(9), &DEFAULT, &BOOST[3], 0);
    let out = Direct.run(&c).into_bytes().unwrap();
    add(&mut v, "app/embed".into(), c);
    let g = Gray::from_rgba(&out, bw, bh);
    add(&mut v, "app/find".into(), Case::new("find", vec![out], vec![bw as u64, bh as u64]));
    for (name, f) in attack::suite() {
        let name = name.replace([' ', ','], "_");
        add(&mut v, format!("app/{name}"), read_case(&f(&g), &DEFAULT));
    }

    // The whole of hiding, every damage tried: an easy picture, two that
    // need more strength, one no strength is enough for, one too small.
    for (i, (kind, w, h)) in [(Kind::Photo, 900, 600), (Kind::Gallery(1), 640, 640), (Kind::Noise, 640, 480), (Kind::Photo, 1200, 90), (Kind::Photo, 15, 300)]
        .into_iter()
        .enumerate()
    {
        add(&mut v, format!("hide/{kind:?}-{w}x{h}"), hide_case(kind, w, h, i as u64));
    }

    for (kind, margin) in [(Kind::Photo, 1.0f32), (Kind::Photo, 0.0), (Kind::Gallery(1), 1.4), (Kind::Lines, 9.0), (Kind::Flat, f32::NAN)] {
        let i = vec![picture(kind, 640, 512, 6), key(77).to_vec(), params(&SMALL)];
        add(&mut v, format!("checked/{kind:?}-{margin}"), Case::new("embed_checked", i, vec![640, 512, bits(margin)]));
    }

    // Refusals.
    let px = picture(Kind::Photo, 40, 30, 1);
    let img = image(&Gray::from_rgba(&px, 40, 30));
    let (p, s, k) = (params(&SMALL), strength(&BOOST[1]), key(1).to_vec());
    let bad = |v: &mut Vec<Named>, i: &str, c: Case| v.push((format!("refused/{i}"), c));
    let e = |rgba: &[u8], w, h, k: &[u8], p: &[u8], s: &[u8], x| {
        Case::new("embed", vec![rgba.to_vec(), k.to_vec(), p.to_vec(), s.to_vec()], vec![w, h, x])
    };
    bad(&mut v, "length", e(&px[1..], 40, 30, &k, &p, &s, 0));
    bad(&mut v, "size", e(&[], 0, 30, &k, &p, &s, 0));
    bad(&mut v, "huge", e(&[], 1 << 32, 1 << 32, &k, &p, &s, 0));
    bad(&mut v, "key", e(&px, 40, 30, &k[1..], &p, &s, 0));
    bad(&mut v, "scramble", e(&px, 40, 30, &k, &p, &s, 4));
    bad(&mut v, "strength", e(&px, 40, 30, &k, &p, &f32s(&[f32::NAN; 5]), 0));
    for q in [f32s(&[1.0, 4.0, 0.3]), params(&Params { cells: 12, ..SMALL }), params(&Params { cell_px: 0.5, ..SMALL }), params(&Params { pilot: 1.5, ..SMALL }), vec![]] {
        bad(&mut v, "params", e(&px, 40, 30, &k, &q, &s, 0));
        bad(&mut v, "params", Case::new("read", vec![px.clone(), q.clone()], vec![40, 30]));
        bad(&mut v, "params", Case::new("read_gray", vec![img.clone(), q.clone()], vec![]));
        bad(&mut v, "params", Case::new("tile", vec![k.clone(), q], vec![0]));
    }
    bad(&mut v, "length", Case::new("read", vec![px[4..].to_vec(), p.clone()], vec![40, 30]));
    bad(&mut v, "thin", Case::new("read", vec![vec![9; 4 * 1100], p.clone()], vec![1, 1100]));
    bad(&mut v, "nan", Case::new("read_gray", vec![image(&Gray::new(4, 4, f32::NAN)), p.clone()], vec![]));
    bad(&mut v, "large", Case::new("read_gray", vec![image(&Gray::new(4, 4, 17.0)), p], vec![]));
    bad(&mut v, "find-length", Case::new("find", vec![px[4..].to_vec()], vec![40, 30]));
    bad(&mut v, "find-small", Case::new("find", vec![px[..4 * 15 * 80].to_vec()], vec![15, 80]));
    bad(&mut v, "find-huge", Case::new("find", vec![vec![]], vec![1 << 31, 1 << 33]));
    bad(&mut v, "to_side", Case::new("to_side", vec![vec![0; 160]], vec![1, 40]));
    bad(&mut v, "format", Case::new("format", vec![k[..15].to_vec()], vec![0]));
    bad(&mut v, "format", Case::new("format", vec![k.clone()], vec![4]));
    bad(&mut v, "key_of", Case::new("key_of", vec![vec![1; 159]], vec![]));
    bad(&mut v, "key_of", Case::new("key_of", vec![vec![2; 160]], vec![]));
    bad(&mut v, "autocorr", Case::new("autocorr", vec![img.clone()], vec![33]));
    bad(&mut v, "autocorr", Case::new("autocorr", vec![img[1..].to_vec()], vec![32]));
    bad(&mut v, "lattices", Case::new("lattices", vec![vec![]], vec![32]));
    bad(&mut v, "orient", Case::new("orient", vec![img.clone(), f32s(&[1.0, 0.0, 0.0, 1.0])], vec![32]));
    let at = f32s(&[20.0, 15.0, 4.0, 0.0, 0.0, 4.0]);
    let flat = f32s(&[20.0, 15.0, 4.0, 1.0, 4.0, 1.0]);
    bad(&mut v, "grow", Case::new("grow", vec![img.clone(), at.clone()], vec![32, bits(4.0), 0]));
    bad(&mut v, "grow", Case::new("grow", vec![img.clone(), flat.clone()], vec![32, bits(4.0), 1]));
    bad(&mut v, "soft", Case::new("soft", vec![img.clone(), at.clone()], vec![32, bits(4.0), 0, 1]));
    bad(&mut v, "soft", Case::new("soft", vec![img.clone(), at.clone()], vec![32, bits(0.5), 0, 0]));
    bad(&mut v, "decode", Case::new("decode", vec![img.clone(), at.clone()], vec![32, 1 << 40, 0, 0]));
    let far = u64s([0, 1 << 21, 0, 1]);
    let ok = u64s([0, 3, 0, 3]);
    let zero = f32s(&[0.0, 0.0]);
    bad(&mut v, "fold", Case::new("fold", vec![img.clone(), at.clone(), far, zero.clone(), vec![]], vec![32]));
    bad(&mut v, "fold", Case::new("fold", vec![img.clone(), at.clone(), ok.clone(), zero.clone(), vec![1]], vec![32]));
    // a homography whose horizon is a cell's row
    let mut h = vec![1.0, 0.0, 0.0, 0.0, 1.0, 1.0, -1.0, 0.0];
    h.extend([0.0, 0.0, 1.0, 0.0, 0.0, 1.0]);
    let h: Vec<u8> = h.iter().flat_map(|x: &f64| x.to_bits().to_le_bytes()).collect();
    bad(&mut v, "fold-horizon", Case::new("fold", vec![img, h, ok, zero, vec![]], vec![32]));
    bad(&mut v, "locate", Case::new("locate", vec![vec![0; 256], vec![0; 252]], vec![8, 0]));
    bad(&mut v, "locate", Case::new("locate", vec![vec![0; 256], vec![0; 256]], vec![8, 65]));
    bad(&mut v, "equalize", Case::new("equalize", vec![vec![0; 256], vec![0; 256]], vec![16]));
    bad(&mut v, "homog", Case::new("homog", vec![vec![], vec![]], vec![0]));
    bad(&mut v, "homog", Case::new("homog", vec![vec![0; 20], vec![0; 7]], vec![0]));
    bad(&mut v, "range", Case::new("range", vec![flat], vec![40, 30, 2]));
    bad(&mut v, "range", Case::new("range", vec![at], vec![40, 30, 17]));
    bad(&mut v, "math", Case::new("math", vec![vec![0; 8]], vec![17]));
    bad(&mut v, "math", Case::new("math", vec![vec![]], vec![0]));
    bad(&mut v, "hide", Case::new("hide", vec![px.clone(), k[1..].to_vec()], vec![40, 30]));
    bad(&mut v, "hide", Case::new("hide", vec![px[4..].to_vec(), k.clone()], vec![40, 30]));
    bad(&mut v, "checked", Case::new("embed_checked", vec![px.clone(), k.clone(), params(&SMALL)], vec![40, 30, 0]));
    bad(&mut v, "hide-thin", Case::new("hide", vec![vec![9; 4 * 16 * 600], k.clone()], vec![16, 600]));
    hardened(&mut v, &k);
    v
}

/// What the hardening is about (blood/picture_key/HARDENING.md).
fn hardened(v: &mut Vec<Named>, k: &[u8]) {
    let mut add = |i: String, c: Case| v.push((format!("hardened/{i}"), c));
    // Shapes at the edge of what is looked at, and far past it.
    for (w, h) in [(102, 102), (103, 103), (2048, 102), (2048, 103), (4096, 204), (4096, 207), (4096, 16), (16, 16384)] {
        for (w, h) in if w == h { vec![(w, h)] } else { vec![(w, h), (h, w)] } {
            let px = vec![128; 4 * w * h];
            add(format!("find-{w}x{h}"), Case::new("find", vec![px.clone()], vec![w as u64, h as u64]));
            if w.min(h) < 100 {
                add(format!("hide-{w}x{h}"), Case::new("hide", vec![px, k.to_vec()], vec![w as u64, h as u64]));
            }
        }
    }
    // A picture that is not all there.
    let (w, h) = (900usize, 800usize);
    let src = picture(Kind::Photo, w, h, 21);
    let px = hidden::embed_scrambled(&src, w, h, &key(21), &DEFAULT, &BOOST[4], 0);
    for (name, part) in [("whole", &px[..]), ("row-short", &px[..4 * w * (h - 1)]), ("byte-short", &px[..px.len() - 1]), ("empty", &[])] {
        add(format!("find-{name}"), Case::new("find", vec![part.to_vec()], vec![w as u64, h as u64]));
        if name != "whole" {
            add(format!("hide-{name}"), Case::new("hide", vec![part.to_vec(), k.to_vec()], vec![w as u64, h as u64]));
        }
    }
    // A perfect pilot over no key, down to cells that spend the budget.
    for cell in [1.25f32, 2.5, 10.0] {
        add(format!("made-slow-{cell}"), read_case(&undecodable(2048, 2048, cell), &DEFAULT));
    }
    // A key's picture on a page of text.
    let (w, h) = (2048usize, 1536usize);
    let g = Gray::from_rgba(&hidden::embed_scrambled(&gallery::gallery(1, w, h), w, h, &key(31), &DEFAULT, &BOOST[2], 0), w, h);
    let page = on_a_page(&g);
    add("page".into(), read_case(&page, &DEFAULT));
    // Lattices that are no tile's, and one that would take a budget to try.
    let img = image(&Gray::new(300, 260, 0.5));
    for (i, l) in [[1e6, 0.0, 0.0, 1.0], [300.5, 0.0, 0.0, 100.0], [0.0; 4], [299.0, 0.0, 298.0, 4.0]].iter().enumerate() {
        add(format!("orient-{i}"), Case::new("orient", vec![img.clone(), f32s(l)], vec![32]));
    }
    // Maps with next to no area, or none.
    for (i, a) in [[0.0, 0.0, 1e-30, 0.0, 0.0, 1e-30], [5.0, 5.0, 0.0, 0.0, 0.0, 0.0], [5.0, 5.0, 1.0, 1.0, 1.0, 1.0], [-1e6, 1e6, 1e-20, 0.0, 0.0, 1.0]].iter().enumerate() {
        add(format!("range-{i}"), Case::new("range", vec![f32s(a)], vec![2048, 1536, 2]));
    }
}

/// A mark whose pilot is perfect and whose data is no key.
pub fn undecodable(w: usize, h: usize, cell: f32) -> Gray {
    let mut r = Rng::new(8);
    let coded: Vec<u8> = (0..crate::picture::hidden::probe::CODED).map(|_| r.below(2) as u8).collect();
    let n = 32usize;
    let t = crate::picture::hidden::probe::tile(n, &coded, 0.3);
    let mut g = Gray::new(w, h, 0.0);
    for y in 0..h {
        for x in 0..w {
            let (u, v) = (x as f32 / cell, y as f32 / cell);
            let (i, j, fu, fv) = (u as usize % n, v as usize % n, u.fract(), v.fract());
            let at = |i: usize, j: usize| t[(j % n) * n + i % n];
            let a = at(i, j) * (1.0 - fu) + at(i + 1, j) * fu;
            let b = at(i, j + 1) * (1.0 - fu) + at(i + 1, j + 1) * fu;
            g.px[y * w + x] = 0.5 + 0.1 * (a * (1.0 - fv) + b * fv);
        }
    }
    g
}

/// `g` at three fifths of its size on a page of its size, lines of text
/// (near enough) around it.
fn on_a_page(g: &Gray) -> Gray {
    let q = g.resize(g.w * 3 / 5, g.h * 3 / 5);
    let mut page = Gray::new(g.w, g.h, 0.85);
    for y in 0..g.h {
        for x in 0..g.w {
            if (y / 14) % 2 == 0 && (x * 7919 + y / 14 * 104_729) % 97 < 30 {
                page.px[y * g.w + x] = 0.2;
            }
        }
    }
    let (a, b) = ((g.w - q.w) / 3, (g.h - q.h) / 2);
    for y in 0..q.h {
        for x in 0..q.w {
            page.px[(y + b) * g.w + x + a] = q.get(x, y);
        }
    }
    page
}
