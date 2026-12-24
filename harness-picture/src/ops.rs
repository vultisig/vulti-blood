//! The seam's operations over the reference, on slices: what
//! blood/picture/seam.blood is on the other side. Each checks its input,
//! then the output's size, then works, as seam/picture.h says.

use crate::picture::hidden::fft::C;
use crate::picture::hidden::image::Gray;
use crate::picture::hidden::{conv, fft, par};
use crate::picture::Rng;
use vb_kit::{VB_NONE, VB_TOO_SMALL};

const MAX_SIDE: u64 = 16384;
const MAX_AREA: u64 = 1 << 26;

fn f32_at(b: &[u8], i: usize) -> f32 {
    f32::from_bits(u32_at(b, i))
}

fn u32_at(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes(b[4 * i..4 * i + 4].try_into().unwrap())
}

fn put_u32(out: &mut [u8], i: usize, x: u32) {
    out[4 * i..4 * i + 4].copy_from_slice(&x.to_le_bytes());
}

fn put_f32(out: &mut [u8], i: usize, x: f32) {
    put_u32(out, i, x.to_bits());
}

fn put_u64(out: &mut [u8], i: usize, x: u64) {
    out[4 * i..4 * i + 8].copy_from_slice(&x.to_le_bytes());
}

/// A float passed as its bits in a u64.
fn scalar(bits: u64) -> Option<f32> {
    u32::try_from(bits).ok().map(f32::from_bits)
}

fn size_ok(w: u64, h: u64) -> bool {
    w <= MAX_SIDE && h <= MAX_SIDE && w * h <= MAX_AREA
}

fn sides(b: &[u8], item: u64) -> Option<(usize, usize)> {
    if b.len() < 8 {
        return None;
    }
    let (w, h) = (u32_at(b, 0) as u64, u32_at(b, 1) as u64);
    (size_ok(w, h) && b.len() as u64 == 8 + item * w * h).then_some((w as usize, h as usize))
}

fn floats(b: &[u8]) -> Vec<f32> {
    b.chunks_exact(4)
        .map(|c| f32::from_bits(u32::from_le_bytes(c.try_into().unwrap())))
        .collect()
}

fn image(b: &[u8]) -> Option<Gray> {
    let (w, h) = sides(b, 4)?;
    Some(Gray { w, h, px: floats(&b[8..]) })
}

fn complex(b: &[u8]) -> Vec<C> {
    b.chunks_exact(8)
        .map(|c| C::new(f32_at(c, 0), f32_at(c, 1)))
        .collect()
}

fn put_floats(out: &mut [u8], xs: &[f32]) {
    for (o, x) in out.chunks_exact_mut(4).zip(xs) {
        o.copy_from_slice(&x.to_bits().to_le_bytes());
    }
}

fn put_image(g: &Gray, out: &mut [u8]) -> i32 {
    put_u32(out, 0, g.w as u32);
    put_u32(out, 1, g.h as u32);
    put_floats(&mut out[8..], &g.px);
    (8 + 4 * g.px.len()) as i32
}

fn put_complex(w: usize, h: usize, a: &[C], out: &mut [u8]) -> i32 {
    put_u32(out, 0, w as u32);
    put_u32(out, 1, h as u32);
    for (o, c) in out[8..].chunks_exact_mut(8).zip(a) {
        put_f32(o, 0, c.re);
        put_f32(o, 1, c.im);
    }
    (8 + 8 * a.len()) as i32
}

fn put_bytes(b: &[u8], out: &mut [u8]) -> i32 {
    put_u32(out, 0, b.len() as u32);
    out[4..4 + b.len()].copy_from_slice(b);
    (4 + b.len()) as i32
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

#[allow(clippy::too_many_arguments)]
pub fn rng(seed: u64, count: u64, a: u64, b: u64, n: u64, p: u64, out: &mut [u8]) -> i32 {
    let (lo, hi, odds) = (some!(scalar(a)), some!(scalar(b)), some!(scalar(p)));
    if n == 0 || count == 0 || count > 1 << 20 {
        return VB_NONE;
    }
    if (out.len() as u64) < 28 * count {
        return VB_TOO_SMALL;
    }
    let mut r = Rng::new(seed);
    for i in 0..count as usize {
        put_u64(out, 7 * i, r.next());
        put_f32(out, 7 * i + 2, r.f());
        put_f32(out, 7 * i + 3, r.range(lo, hi));
        put_u64(out, 7 * i + 4, r.below(n as usize) as u64);
        put_u32(out, 7 * i + 6, r.chance(odds) as u32);
    }
    (28 * count) as i32
}

pub fn from_rgba(rgba: &[u8], w: u64, h: u64, out: &mut [u8]) -> i32 {
    if !size_ok(w, h) {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * w * h {
        return VB_TOO_SMALL;
    }
    put_image(&Gray::from_rgba(rgba, w as usize, h as usize), out)
}

pub fn to_rgba(img: &[u8], out: &mut [u8]) -> i32 {
    let g = some!(image(img));
    if out.len() < 4 + 4 * g.px.len() {
        return VB_TOO_SMALL;
    }
    put_bytes(&g.to_rgba(), out)
}

pub fn sample(img: &[u8], points: &[u8], out: &mut [u8]) -> i32 {
    let g = some!(image(img));
    let n = points.len() / 8;
    if g.w < 2 || g.h < 2 || n == 0 || points.len() != 8 * n || points.len() > 1 << 27 {
        return VB_NONE;
    }
    if (0..2 * n).any(|i| f32_at(points, i) >= 18446744073709551616.0) {
        return VB_NONE;
    }
    if out.len() < 12 * n {
        return VB_TOO_SMALL;
    }
    for i in 0..n {
        let (x, y) = (f32_at(points, 2 * i), f32_at(points, 2 * i + 1));
        let s = g.sample(x, y);
        put_u32(out, 3 * i, s.is_some() as u32);
        put_f32(out, 3 * i + 1, s.unwrap_or(0.0));
        put_f32(out, 3 * i + 2, g.sample_clamped(x, y));
    }
    (12 * n) as i32
}

pub fn blur(img: &[u8], sigma: u64, out: &mut [u8]) -> i32 {
    let s = some!(scalar(sigma));
    let (w, h) = some!(sides(img, 4));
    if w * h == 0 || s > 4096.0 {
        return VB_NONE;
    }
    if out.len() < img.len() {
        return VB_TOO_SMALL;
    }
    put_image(&some!(image(img)).blur(s), out)
}

pub fn resize(img: &[u8], nw: u64, nh: u64, out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(img, 4));
    if w < 2 || h < 2 || nw == 0 || nh == 0 || !size_ok(nw, nh) {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * nw * nh {
        return VB_TOO_SMALL;
    }
    put_image(&some!(image(img)).resize(nw as usize, nh as usize), out)
}

pub fn noise(w: u64, h: u64, scale: u64, seed: u64, out: &mut [u8]) -> i32 {
    let s = some!(scalar(scale));
    if !size_ok(w, h) {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * w * h {
        return VB_TOO_SMALL;
    }
    put_image(&Gray::noise(w as usize, h as usize, s, seed), out)
}

pub fn fbm(w: u64, h: u64, scale: u64, octaves: u64, seed: u64, out: &mut [u8]) -> i32 {
    let s = some!(scalar(scale));
    if !size_ok(w, h) || octaves > 32 {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * w * h {
        return VB_TOO_SMALL;
    }
    put_image(&Gray::fbm(w as usize, h as usize, s, octaves as u32, seed), out)
}

pub fn crop(img: &[u8], x0: u64, y0: u64, w: u64, h: u64, out: &mut [u8]) -> i32 {
    let (iw, ih) = some!(sides(img, 4));
    if !size_ok(w, h) || x0 > 1 << 32 || y0 > 1 << 32 {
        return VB_NONE;
    }
    if h > 0 && (y0 + h - 1) * iw as u64 + x0 + w > (iw * ih) as u64 {
        return VB_NONE;
    }
    if (out.len() as u64) < 8 + 4 * w * h {
        return VB_TOO_SMALL;
    }
    let g = some!(image(img));
    put_image(&g.crop(x0 as usize, y0 as usize, w as usize, h as usize), out)
}

pub fn whiten(img: &[u8], sigma: u64, smooth: u64, out: &mut [u8]) -> i32 {
    let (s, m) = (some!(scalar(sigma)), some!(scalar(smooth)));
    let (w, h) = some!(sides(img, 4));
    if w * h == 0 || s > 1024.0 || m > 4096.0 {
        return VB_NONE;
    }
    if out.len() < img.len() {
        return VB_TOO_SMALL;
    }
    put_image(&some!(image(img)).whiten(s, m), out)
}

pub fn fft2(a: &[u8], inverse: u64, out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(a, 8));
    if !w.is_power_of_two() || !h.is_power_of_two() || inverse > 1 {
        return VB_NONE;
    }
    if out.len() < a.len() {
        return VB_TOO_SMALL;
    }
    let mut v = complex(&a[8..]);
    fft::fft2(&mut v, w, h, inverse == 1);
    put_complex(w, h, &v, out)
}

pub fn fft2_part(a: &[u8], inverse: u64, rows: &[u8], cols: &[u8], out: &mut [u8]) -> i32 {
    let (w, h) = some!(sides(a, 8));
    if !w.is_power_of_two() || !h.is_power_of_two() || inverse > 1 {
        return VB_NONE;
    }
    if rows.len() != h || cols.len() != w {
        return VB_NONE;
    }
    if out.len() < a.len() {
        return VB_TOO_SMALL;
    }
    let mut v = complex(&a[8..]);
    fft::fft2_part(&mut v, w, h, inverse == 1, |y| rows[y] != 0, |x| cols[x] != 0);
    put_complex(w, h, &v, out)
}

pub fn xcorr(f: &[u8], g: &[u8], n: u64, out: &mut [u8]) -> i32 {
    if !size_ok(n, n) || !n.is_power_of_two() {
        return VB_NONE;
    }
    let len = (4 * n * n) as usize;
    if f.len() != len || g.len() != len {
        return VB_NONE;
    }
    if out.len() < len {
        return VB_TOO_SMALL;
    }
    put_floats(out, &fft::xcorr(&floats(f), &floats(g), n as usize));
    len as i32
}

pub fn conv_encode(bits: &[u8], out: &mut [u8]) -> i32 {
    if bits.len() > 1 << 24 {
        return VB_NONE;
    }
    if out.len() < 4 + 3 * (bits.len() + conv::TAIL) {
        return VB_TOO_SMALL;
    }
    put_bytes(&conv::encode(bits), out)
}

pub fn conv_decode(soft: &[u8], out: &mut [u8]) -> i32 {
    if soft.len() % 4 != 0 || soft.len() > 1 << 26 {
        return VB_NONE;
    }
    if out.len() < 4 + (soft.len() / 12).saturating_sub(conv::TAIL) {
        return VB_TOO_SMALL;
    }
    put_bytes(&conv::decode(&floats(soft)), out)
}

pub fn par_map(items: &[u8], out: &mut [u8]) -> i32 {
    let n = items.len() / 4;
    if n == 0 || items.len() != 4 * n || n > 1 << 20 {
        return VB_NONE;
    }
    if out.len() < 8 * n {
        return VB_TOO_SMALL;
    }
    let seeds: Vec<u32> = (0..n).map(|i| u32_at(items, i)).collect();
    let r = par::map(&seeds, |&s| Rng::new(s as u64).next());
    for (i, x) in r.iter().enumerate() {
        put_u64(out, 2 * i, *x);
    }
    (8 * n) as i32
}
