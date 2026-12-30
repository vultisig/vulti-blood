//! The seam's operations over the reference, on slices: what
//! blood/picture_gallery/seam.blood is on the other side. Each checks its
//! input, then the output's size, then works, as seam/picture_gallery.h
//! says.

use crate::picture::hidden::attack::{self, Printer};
use crate::picture::hidden::gallery::{self, GALLERY, STYLES, VARIANTS};
use crate::picture::hidden::image::Gray;
use std::hint::black_box;
use vb_kit::{VB_NONE, VB_TOO_SMALL};

const MAX_SIDE: u64 = 16384;
const MAX_AREA: u64 = 1 << 26;

fn u32_at(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes(b[4 * i..4 * i + 4].try_into().unwrap())
}

fn f32_at(b: &[u8], i: usize) -> f32 {
    f32::from_bits(u32_at(b, i))
}

fn scalar(bits: u64) -> Option<f32> {
    u32::try_from(bits).ok().map(f32::from_bits)
}

fn size_ok(w: u64, h: u64) -> bool {
    w <= MAX_SIDE && h <= MAX_SIDE && w * h <= MAX_AREA
}

fn sides(b: &[u8]) -> Option<(u64, u64)> {
    if b.len() < 8 {
        return None;
    }
    let (w, h) = (u32_at(b, 0) as u64, u32_at(b, 1) as u64);
    (size_ok(w, h) && b.len() as u64 == 8 + 4 * w * h).then_some((w, h))
}

fn image(b: &[u8]) -> Option<Gray> {
    let (w, h) = sides(b)?;
    let px = (2..b.len() / 4).map(|i| f32_at(b, i)).collect();
    Some(Gray { w: w as usize, h: h as usize, px })
}

fn put_image(g: &Gray, out: &mut [u8]) -> i32 {
    out[..4].copy_from_slice(&(g.w as u32).to_le_bytes());
    out[4..8].copy_from_slice(&(g.h as u32).to_le_bytes());
    for (o, x) in out[8..].chunks_exact_mut(4).zip(&g.px) {
        o.copy_from_slice(&x.to_bits().to_le_bytes());
    }
    (8 + 4 * g.px.len()) as i32
}

fn put(bytes: &[u8], out: &mut [u8]) -> i32 {
    if out.len() < bytes.len() {
        return VB_TOO_SMALL;
    }
    out[..bytes.len()].copy_from_slice(bytes);
    bytes.len() as i32
}

fn put_text(s: &str, out: &mut [u8]) -> i32 {
    put(&[&(s.len() as u32).to_le_bytes(), s.as_bytes()].concat(), out)
}

/// `Some(x)`'s value, or no result.
macro_rules! some {
    ($e:expr) => {
        match $e {
            Some(v) => v,
            None => return VB_NONE,
        }
    };
}

pub fn info(out: &mut [u8]) -> i32 {
    let v = [STYLES.len(), VARIANTS, GALLERY].map(|x| (x as u32).to_le_bytes());
    put(&v.concat(), out)
}

pub fn style_of(index: u64, out: &mut [u8]) -> i32 {
    let s = gallery::style_of(index as usize);
    let i = STYLES.iter().position(|x| *x == s).unwrap();
    put(&(i as u32).to_le_bytes(), out)
}

pub fn variant_of(index: u64, out: &mut [u8]) -> i32 {
    put(&(gallery::variant_of(index as usize) as u32).to_le_bytes(), out)
}

pub fn name_of(index: u64, out: &mut [u8]) -> i32 {
    put_text(gallery::name_of(index as usize), out)
}

pub fn style_name(style: u64, out: &mut [u8]) -> i32 {
    put_text(some!(STYLES.get(style as usize)).name(), out)
}

/// The bytes of a `w x h` picture: 0 for one that comes out empty, which is
/// then drawn all the same, to see that it does.
fn rgba_len(w: u64, h: u64) -> u64 {
    let side = gallery::MAX_SIDE as u64;
    if w > side || h > side || w * h > gallery::MAX_PIXELS as u64 {
        return 0;
    }
    4 * w * h
}

fn put_rgba(px: &[u8], out: &mut [u8]) -> i32 {
    if px.is_empty() {
        return VB_NONE;
    }
    put(px, out)
}

pub fn gallery(index: u64, w: u64, h: u64, out: &mut [u8]) -> i32 {
    if (out.len() as u64) < rgba_len(w, h) {
        return VB_TOO_SMALL;
    }
    put_rgba(&gallery::gallery(index as usize, w as usize, h as usize), out)
}

pub fn render(style: u64, variant: u64, seed: u64, w: u64, h: u64, out: &mut [u8]) -> i32 {
    let s = *some!(STYLES.get(style as usize));
    if (out.len() as u64) < rgba_len(w, h) {
        return VB_TOO_SMALL;
    }
    put_rgba(&gallery::render(s, variant as usize, seed, w as usize, h as usize), out)
}

pub fn jpeg(img: &[u8], q: u64, out: &mut [u8]) -> i32 {
    some!(sides(img));
    let q = some!(u32::try_from(q).ok());
    if out.len() < img.len() {
        return VB_TOO_SMALL;
    }
    put_image(&attack::jpeg(&some!(image(img)), q), out)
}

pub fn noise(img: &[u8], sigma: u64, seed: u64, out: &mut [u8]) -> i32 {
    some!(sides(img));
    let sigma = some!(scalar(sigma));
    if out.len() < img.len() {
        return VB_TOO_SMALL;
    }
    put_image(&attack::noise(&some!(image(img)), sigma, seed), out)
}

pub fn quantize(img: &[u8], out: &mut [u8]) -> i32 {
    some!(sides(img));
    if out.len() < img.len() {
        return VB_TOO_SMALL;
    }
    put_image(&attack::quantize(&some!(image(img))), out)
}

/// The size `shrink` comes to.
fn shrunk(w: u64, h: u64, longest: u64) -> (u64, u64) {
    let f = longest as f32 / w.max(h) as f32;
    (((w as f32 * f).round() as u64).max(1), ((h as f32 * f).round() as u64).max(1))
}

pub fn shrink(img: &[u8], longest: u64, out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(img));
    if longest > MAX_SIDE {
        return VB_NONE;
    }
    let (nw, nh) = shrunk(w, h, longest);
    if !size_ok(nw, nh) {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * nw * nh {
        return VB_TOO_SMALL;
    }
    put_image(&attack::shrink(&some!(image(img)), longest as usize), out)
}

const SHOT: usize = 8 + 4 * 1170 * 2532;

pub fn screenshot(img: &[u8], out: &mut [u8]) -> i32 {
    some!(sides(img));
    if out.len() < SHOT {
        return VB_TOO_SMALL;
    }
    put_image(&attack::screenshot(&some!(image(img))), out)
}

/// The print is held at twice the picture's size, several times over: a
/// limit on the memory of one call, not on what the Rust can take.
fn print_ok(w: u64, h: u64) -> bool {
    w * h <= 1 << 24
}

/// The bytes of a photo asked to be `span` across, which [`attack`] holds to
/// 1 to 8192.
fn photo_len(span: f32) -> usize {
    let span = if span.is_nan() { 1.0 } else { span.clamp(1.0, 8192.0) };
    8 + 4 * (span * 1.5) as usize * (span * 1.2) as usize
}

#[allow(clippy::too_many_arguments)]
pub fn print_photo(img: &[u8], printer: u64, span: u64, tilt: u64, rot: u64, seed: u64, out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(img));
    let (span, tilt, rot) = (some!(scalar(span)), some!(scalar(tilt)), some!(scalar(rot)));
    let printer = match printer {
        0 => Printer::Inkjet,
        1 => Printer::Laser,
        _ => return VB_NONE,
    };
    if !print_ok(w, h) {
        return VB_NONE;
    }
    if out.len() < photo_len(span) {
        return VB_TOO_SMALL;
    }
    put_image(&attack::print_photo(&some!(image(img)), printer, span, tilt, rot, seed), out)
}

pub fn suite_name(index: u64, out: &mut [u8]) -> i32 {
    put_text(some!(attack::suite().get(index as usize)).0, out)
}

pub fn suite(img: &[u8], index: u64, out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(img));
    let suite = attack::suite();
    let (_, damage) = some!(suite.get(index as usize));
    if !print_ok(w, h) {
        return VB_NONE;
    }
    let area = |(w, h): (u64, u64)| 8 + 4 * (w * h) as usize;
    let need = match index {
        0 | 1 => img.len(),
        2 => SHOT,
        3 => area(shrunk(1170, 2532, 1899)),
        4 => area(shrunk(w, h, 800)),
        5 | 6 => photo_len(1800.0),
        _ => photo_len(1100.0),
    };
    if out.len() < need {
        return VB_TOO_SMALL;
    }
    put_image(&damage(&some!(image(img))), out)
}

/// gallery.rs's `times`, which like the rest of its `Steady` is private
/// there; so [`math`] has these written out, and the pictures themselves
/// check that they are the same.
fn times(mut x: f32, mut n: u32) -> f32 {
    let mut out = 1.0;
    while n > 0 {
        if n & 1 == 1 {
            out *= x;
        }
        x *= x;
        n >>= 1;
    }
    out
}

pub fn math(xs: &[u8], ys: &[u8], which: u64, out: &mut [u8]) -> i32 {
    let n = xs.len() / 4;
    if n == 0 || xs.len() != 4 * n || ys.len() != xs.len() || n > 1 << 20 || which > 19 {
        return VB_NONE;
    }
    if which == 5 && (0..n).any(|i| u32_at(ys, i) > 64) || which == 6 && (0..n).any(|i| f32_at(ys, i) == 0.0) {
        return VB_NONE;
    }
    if out.len() < 8 * n {
        return VB_TOO_SMALL;
    }
    let one = |x: f32| (if x.is_nan() { f32::NAN } else { x }).to_bits() as u64;
    let two = |x: f64| (if x.is_nan() { f64::NAN } else { x }).to_bits();
    for i in 0..n {
        let (x, y) = (f32_at(xs, i), f32_at(ys, i));
        let r = match which {
            0 => one(x.cos()),
            1 => one((x as f64).sin() as f32),
            2 => one(x.ln()),
            3 => one(x.powf(y)),
            4 => one(x.hypot(y)),
            5 => one(times(x, y.to_bits())),
            6 => one(x.rem_euclid(y)),
            7 => one(x % y),
            8 => one(x.round()),
            9 => one(x.floor()),
            10 => one(x.fract()),
            11 => one(x.max(y)),
            12 => one(x.min(y)),
            13 => (x.total_cmp(&y) as i64 + 1) as u64,
            14 => one(x.signum()),
            15 => two((x as f64).to_radians().sin()),
            16 => two(black_box((x as f64).to_radians()).cos()),
            17 => one(black_box(x as f64).cos() as f32),
            18 => one((x as f64).powf(y as f64) as f32),
            _ => one((x as f64).exp() as f32),
        };
        out[8 * i..8 * i + 8].copy_from_slice(&r.to_le_bytes());
    }
    (8 * n) as i32
}
