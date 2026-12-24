//! The seam's operations over the reference, on slices: what
//! blood/picture_key/seam.blood is on the other side. Each checks its
//! input, then the output's size where it is known, then works, as
//! seam/picture_key.h says.

use crate::picture::hidden::image::Gray;
use crate::picture::hidden::probe::reading::{self, Start, Warp};
use crate::picture::hidden::probe::{self, CODED};
use crate::picture::hidden::{self, Params, Reading, Strength, KEY, SCRAMBLES, SIDE};
use vb_kit::{Frame, VB_NONE, VB_TOO_SMALL};

const MAX_SIDE: u64 = 16384;
const MAX_AREA: u64 = 1 << 26;

fn u32_at(b: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(b[at..at + 4].try_into().unwrap())
}

fn u64_at(b: &[u8], at: usize) -> u64 {
    u64::from_le_bytes(b[at..at + 8].try_into().unwrap())
}

fn i64_at(b: &[u8], at: usize) -> i64 {
    u64_at(b, at) as i64
}

fn f32_at(b: &[u8], at: usize) -> f32 {
    f32::from_bits(u32_at(b, at))
}

fn put_all(f: &mut Frame, xs: &[f32]) {
    for x in xs {
        f.f32(*x);
    }
}

fn give(r: Frame, out: &mut [u8]) -> i32 {
    let r = r.into_vec();
    if out.len() < r.len() {
        return VB_TOO_SMALL;
    }
    out[..r.len()].copy_from_slice(&r);
    r.len() as i32
}

fn scalar(bits: u64) -> Option<f32> {
    u32::try_from(bits).ok().map(f32::from_bits)
}

fn size_ok(w: u64, h: u64) -> bool {
    w <= MAX_SIDE && h <= MAX_SIDE && w * h <= MAX_AREA
}

fn floats(b: &[u8]) -> Vec<f32> {
    b.chunks_exact(4)
        .map(|c| f32::from_bits(u32::from_le_bytes(c.try_into().unwrap())))
        .collect()
}

/// Whether every f32 is finite and at most `most` in size.
fn all_within(b: &[u8], most: f32) -> bool {
    floats(b).iter().all(|x| x.abs() <= most)
}

fn image(b: &[u8], long: u64) -> Option<Gray> {
    if b.len() < 8 {
        return None;
    }
    let (w, h) = (u32_at(b, 0) as u64, u32_at(b, 4) as u64);
    if w < 2 || h < 2 || !size_ok(w, h) || w > long || h > long || b.len() as u64 != 8 + 4 * w * h {
        return None;
    }
    all_within(&b[8..], 16.0).then(|| Gray { w: w as usize, h: h as usize, px: floats(&b[8..]) })
}

fn key(b: &[u8]) -> Option<[u8; KEY]> {
    b.try_into().ok()
}

fn cells_ok(n: u64) -> bool {
    [8, 16, 32, 64, 128].contains(&n)
}

fn params(b: &[u8]) -> Option<Params> {
    if b.len() != 12 {
        return None;
    }
    let p = Params { cells: u32_at(b, 0) as usize, cell_px: f32_at(b, 4), pilot: f32_at(b, 8) };
    (cells_ok(p.cells as u64) && (1.0..=64.0).contains(&p.cell_px) && (0.0..=1.0).contains(&p.pilot)).then_some(p)
}

fn scaled(x: u64, f: f32) -> u64 {
    ((x as f32 * f).round() as u64).max(1)
}

/// Whether a resize inside `read` would meet a side under 2, where the
/// Rust panics (tests/seam.rs shows it does).
pub fn too_thin(w: u64, h: u64) -> bool {
    let (long, short) = (w.max(h), w.min(h));
    (long > 1024 && short < 2) || (long > 2048 && scaled(short, 2048.0 / long as f32) < 2)
}

fn put_reading(f: &mut Frame, r: &Reading) {
    f.raw(&r.key).f32(r.snr).f32(r.cell_px);
}

fn reading_of(r: Option<Reading>) -> Frame {
    let mut f = Frame::new();
    f.u32(r.is_some() as u32);
    if let Some(r) = &r {
        put_reading(&mut f, r);
    }
    f
}

fn found_key(k: Option<[u8; KEY]>) -> Frame {
    let mut f = Frame::new();
    f.u32(k.is_some() as u32);
    if let Some(k) = &k {
        f.raw(k);
    }
    f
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

macro_rules! none_if {
    ($e:expr) => {
        if $e {
            return VB_NONE;
        }
    };
}

macro_rules! fits {
    ($out:ident, $n:expr) => {
        if ($out.len() as u64) < $n as u64 {
            return VB_TOO_SMALL;
        }
    };
}

#[allow(clippy::too_many_arguments)]
pub fn embed(rgba: &[u8], w: u64, h: u64, k: &[u8], p: &[u8], strength: &[u8], scramble: u64, out: &mut [u8]) -> i32 {
    let k = some!(key(k));
    let p = some!(params(p));
    none_if!(!size_ok(w, h) || w * h == 0 || rgba.len() as u64 != 4 * w * h);
    none_if!(strength.len() != 20 || !all_within(strength, 4.0) || scramble >= SCRAMBLES as u64);
    fits!(out, rgba.len());
    let s = floats(strength);
    let s = Strength { floor: s[0], gain: s[1], ceil: s[2], contrast: s[3], mottle: s[4] };
    let r = hidden::embed_scrambled(rgba, w as usize, h as usize, &k, &p, &s, scramble as usize);
    give(Frame(r), out)
}

pub fn read(rgba: &[u8], w: u64, h: u64, p: &[u8], out: &mut [u8]) -> i32 {
    let p = some!(params(p));
    none_if!(!size_ok(w, h) || w * h == 0 || rgba.len() as u64 != 4 * w * h || too_thin(w, h));
    give(reading_of(hidden::read(rgba, w as usize, h as usize, &p)), out)
}

pub fn read_gray(img: &[u8], p: &[u8], out: &mut [u8]) -> i32 {
    let p = some!(params(p));
    let g = some!(image(img, MAX_SIDE));
    none_if!(too_thin(g.w as u64, g.h as u64));
    give(reading_of(hidden::read_gray(&g, &p)), out)
}

pub fn find(rgba: &[u8], w: u64, h: u64, out: &mut [u8]) -> i32 {
    none_if!(!size_ok(w, h) || too_thin(w, h));
    give(found_key(hidden::find(rgba, w as usize, h as usize)), out)
}

pub fn to_side(rgba: &[u8], w: u64, h: u64, out: &mut [u8]) -> i32 {
    none_if!(!size_ok(w, h) || w < 2 || h < 2 || rgba.len() as u64 != 4 * w * h);
    let f = SIDE as f32 / w.max(h) as f32;
    fits!(out, 8 + 4 * scaled(w, f) * scaled(h, f));
    let (r, nw, nh) = probe::to_side(rgba, w as usize, h as usize);
    let mut f = Frame::new();
    f.u32(nw as u32).u32(nh as u32).raw(&r);
    give(f, out)
}

pub fn format(k: &[u8], scramble: u64, out: &mut [u8]) -> i32 {
    let k = some!(key(k));
    none_if!(scramble >= SCRAMBLES as u64);
    let mut f = Frame(probe::message_bits(&k));
    f.raw(&probe::coded_of(&k, scramble as usize));
    give(f, out)
}

pub fn key_of(bits: &[u8], out: &mut [u8]) -> i32 {
    none_if!(bits.len() != 160 || bits.iter().any(|b| *b > 1));
    give(found_key(probe::key_of(bits)), out)
}

pub fn layout(cells: u64, out: &mut [u8]) -> i32 {
    none_if!(!cells_ok(cells));
    fits!(out, 10 * cells * cells);
    let (sign, bit, pilot) = probe::layout(cells as usize);
    let mut f = Frame::new();
    put_all(&mut f, &sign);
    for b in bit {
        f.raw(&b.to_le_bytes());
    }
    put_all(&mut f, &pilot);
    give(f, out)
}

pub fn tile(k: &[u8], scramble: u64, p: &[u8], out: &mut [u8]) -> i32 {
    let k = some!(key(k));
    let p = some!(params(p));
    none_if!(scramble >= SCRAMBLES as u64);
    fits!(out, 4 * p.cells * p.cells);
    let mut f = Frame::new();
    put_all(&mut f, &probe::tile(p.cells, &probe::coded_of(&k, scramble as usize), p.pilot));
    give(f, out)
}

pub fn constants(out: &mut [u8]) -> i32 {
    let mut f = Frame::new();
    f.u32(KEY as u32).u32(CODED as u32).u32(SCRAMBLES as u32).u32(SIDE as u32).f32(hidden::MARGIN);
    let p = hidden::DEFAULT;
    f.u32(p.cells as u32).f32(p.cell_px).f32(p.pilot);
    for s in hidden::BOOST {
        f.f32(s.floor).f32(s.gain).f32(s.ceil).f32(s.contrast).f32(s.mottle);
    }
    give(f, out)
}

pub fn autocorr(img: &[u8], cells: u64, out: &mut [u8]) -> i32 {
    let g = some!(image(img, 1024));
    none_if!(!cells_ok(cells));
    let m = g.w.min(g.h) + 9;
    fits!(out, 1024 + 4 * m * m);
    let mut f = Frame::new();
    match reading::autocorr(&g, cells as usize) {
        None => {
            f.u32(0);
        }
        Some(a) => {
            f.u32(1);
            put_all(&mut f, &a.limits);
            f.u32(a.peaks.len() as u32);
            a.peaks.iter().for_each(|p| put_all(&mut f, p));
            f.u32(a.side as u32);
            put_all(&mut f, &a.hp);
        }
    }
    give(f, out)
}

pub fn lattices(img: &[u8], cells: u64, out: &mut [u8]) -> i32 {
    let g = some!(image(img, 2048));
    none_if!(!cells_ok(cells) || too_thin(g.w as u64, g.h as u64));
    let ls = reading::all_lattices(&g, cells as usize);
    let mut f = Frame::new();
    f.u32(ls.len() as u32);
    ls.iter().for_each(|l| put_all(&mut f, l));
    give(f, out)
}

pub fn orient(img: &[u8], cells: u64, lattice: &[u8], out: &mut [u8]) -> i32 {
    let g = some!(image(img, 2048));
    none_if!(!cells_ok(cells) || lattice.len() != 16 || !all_within(lattice, 1e6));
    let l = floats(lattice);
    let cp = (l[0] * l[3] - l[1] * l[2]).abs().sqrt() / cells as f32;
    none_if!(!(1.0..=64.0).contains(&cp));
    let (cp, ways) = reading::orient(&g, cells as usize, [l[0], l[1], l[2], l[3]]).expect("a cell of 1 pixel");
    let mut f = Frame::new();
    f.f32(cp).u32(ways.len() as u32);
    for (z, u, v, d) in ways {
        f.f32(z);
        [u, v, d].iter().for_each(|x| put_all(&mut f, x));
    }
    give(f, out)
}

fn affine(b: &[u8]) -> Option<[f32; 6]> {
    if b.len() != 24 || !all_within(&b[..8], 1e5) || !all_within(&b[8..], 256.0) {
        return None;
    }
    let a: [f32; 6] = floats(b).try_into().unwrap();
    ((a[2] * a[5] - a[3] * a[4]).abs() >= 0.25).then_some(a)
}

fn start(img: &[u8], cells: u64, at: &[u8], cp: u64) -> Option<Start> {
    let g = image(img, 2048)?;
    let c = scalar(cp)?;
    let a = affine(at)?;
    if !cells_ok(cells) || !(1.0..=64.0).contains(&c) {
        return None;
    }
    let r = reading::range(a, g.w, g.h, 2);
    if (r[1] - r[0] + 1) * (r[3] - r[2] + 1) > 1 << 24 {
        return None;
    }
    Some(Start::new(&g, cells as usize, a, c))
}

fn put_homog(f: &mut Frame, h: &[f64]) {
    for x in h {
        f.f64(*x);
    }
}

pub fn grow(img: &[u8], cells: u64, at: &[u8], cp: u64, t: u64, out: &mut [u8]) -> i32 {
    none_if!(!(1..=2).contains(&t));
    let s = some!(start(img, cells, at, cp));
    let mut f = Frame::new();
    match s.grow(t as i64) {
        None => {
            f.u32(0);
        }
        Some((h, (k, w))) => {
            f.u32(1);
            put_homog(&mut f, &h);
            for x in k {
                f.u64(x as u64);
            }
            put_all(&mut f, &w);
        }
    }
    give(f, out)
}

pub fn soft(img: &[u8], cells: u64, at: &[u8], cp: u64, t: u64, weighted: u64, out: &mut [u8]) -> i32 {
    none_if!(t > 2 || weighted > 1 || (t == 0 && weighted == 1));
    let s = some!(start(img, cells, at, cp));
    let mut f = Frame::new();
    let r = s.soft(t as i64, weighted == 1);
    f.u32(r.is_some() as u32);
    if let Some((off, l)) = r {
        put_all(&mut f, &off);
        put_all(&mut f, &l);
    }
    give(f, out)
}

pub fn decode(img: &[u8], cells: u64, at: &[u8], cp: u64, t: u64, weighted: u64, out: &mut [u8]) -> i32 {
    none_if!(t > 2 || weighted > 1 || (t == 0 && weighted == 1));
    let s = some!(start(img, cells, at, cp));
    let mut f = Frame::new();
    match s.decode(t as i64, weighted == 1) {
        None => {
            f.u32(0);
        }
        Some(None) => {
            f.u32(1);
        }
        Some(Some(r)) => {
            f.u32(2);
            put_reading(&mut f, &r);
        }
    }
    give(f, out)
}

fn warp(b: &[u8]) -> Option<Warp> {
    if b.len() != 112 {
        return affine(b).map(Warp::Affine);
    }
    let h: [f64; 14] = std::array::from_fn(|i| f64::from_bits(u64_at(b, 8 * i)));
    (h.iter().all(|x| x.is_finite()) && h[10] != 0.0).then_some(Warp::Homog(h))
}

fn trust(b: &[u8]) -> Option<reading::Trust> {
    if b.len() < 40 {
        return None;
    }
    let k: [i64; 5] = std::array::from_fn(|i| i64_at(b, 8 * i));
    if !(1..=1 << 20).contains(&k[2]) || !(1..=1 << 10).contains(&k[3]) || !(1..=1 << 10).contains(&k[4]) {
        return None;
    }
    if k[0].unsigned_abs() > 1 << 20 || k[1].unsigned_abs() > 1 << 20 {
        return None;
    }
    if b.len() as i64 != 40 + 4 * k[3] * k[4] || !all_within(&b[40..], 1e6) {
        return None;
    }
    Some((k, floats(&b[40..])))
}

fn range_at(b: &[u8]) -> Option<[i64; 4]> {
    if b.len() != 32 {
        return None;
    }
    let r: [i64; 4] = std::array::from_fn(|i| i64_at(b, 8 * i));
    if r.iter().any(|x| x.unsigned_abs() > 1 << 20) || r[1] < r[0] || r[3] < r[2] {
        return None;
    }
    ((r[1] - r[0] + 1) * (r[3] - r[2] + 1) <= 1 << 20).then_some(r)
}

pub fn fold(img: &[u8], cells: u64, map: &[u8], range: &[u8], off: &[u8], weights: &[u8], out: &mut [u8]) -> i32 {
    let g = some!(image(img, 2048));
    let m = some!(warp(map));
    let r = some!(range_at(range));
    none_if!(!cells_ok(cells) || off.len() != 8 || !all_within(off, 64.0));
    let w = trust(weights);
    none_if!(w.is_none() && !weights.is_empty());
    let d = [f32_at(off, 0), f32_at(off, 4)];
    for v in r[2]..=r[3] {
        for u in r[0]..=r[1] {
            let p = m.at(u as f32 + d[0], v as f32 + d[1]);
            none_if!(p[0] >= 9223372036854775808.0 || p[1] >= 9223372036854775808.0);
        }
    }
    fits!(out, 4 * cells * cells);
    let mut f = Frame::new();
    put_all(&mut f, &reading::folded(&g, &m, r, cells as usize, d, w));
    give(f, out)
}

fn lists_ok(f: &[u8], pilot: &[u8], n: u64) -> bool {
    let len = 4 * n.min(1 << 20) * n.min(1 << 20);
    cells_ok(n)
        && f.len() as u64 == len
        && pilot.len() as u64 == len
        && all_within(f, 1e6)
        && all_within(pilot, 1e6)
}

pub fn locate(f: &[u8], pilot: &[u8], cells: u64, window: u64, out: &mut [u8]) -> i32 {
    none_if!(!lists_ok(f, pilot, cells) || (window > 64 && window != 1 << 32));
    let win = (window <= 64).then_some(window as i64);
    let at = reading::located(&floats(f), &floats(pilot), cells as usize, win);
    let mut r = Frame::new();
    r.u32(at.is_some() as u32);
    if let Some((d, z)) = at {
        put_all(&mut r, &d);
        r.f32(z);
    }
    give(r, out)
}

pub fn equalize(f: &[u8], pilot: &[u8], cells: u64, out: &mut [u8]) -> i32 {
    none_if!(!lists_ok(f, pilot, cells));
    fits!(out, f.len());
    let mut r = Frame::new();
    put_all(&mut r, &reading::equalized(&floats(f), &floats(pilot), cells as usize));
    give(r, out)
}

pub fn homog(points: &[u8], tol: u64, probes: &[u8], out: &mut [u8]) -> i32 {
    let n = points.len() / 20;
    let tol = some!(scalar(tol));
    none_if!(n == 0 || n > 1 << 16 || points.len() != 20 * n || !all_within(points, 1e6));
    none_if!(probes.len() % 8 != 0 || probes.len() > 1 << 16 || !all_within(probes, 1e6));
    let pts: Vec<_> = floats(points).chunks_exact(5).map(|c| ([c[0], c[1]], [c[2], c[3]], c[4])).collect();
    let probes: Vec<_> = floats(probes).chunks_exact(2).map(|c| [c[0], c[1]]).collect();
    let mut f = Frame::new();
    match reading::fitted(&pts, tol, &probes) {
        None => {
            f.u32(0);
        }
        Some((h, at)) => {
            f.u32(1);
            put_homog(&mut f, &h);
            at.iter().for_each(|p| put_all(&mut f, p));
        }
    }
    give(f, out)
}

pub fn range(a: &[u8], w: u64, h: u64, pad: u64, out: &mut [u8]) -> i32 {
    none_if!(a.len() != 24 || !all_within(a, 1e6) || !size_ok(w, h) || pad > 16);
    let a: [f32; 6] = floats(a).try_into().unwrap();
    let det = (a[2] * a[5] - a[3] * a[4]).abs();
    none_if!(det.is_nan() || det < 1e-6);
    let mut f = Frame::new();
    for x in reading::range(a, w as usize, h as usize, pad as i64) {
        f.u64(x as u64);
    }
    give(f, out)
}

fn bits32(x: f32) -> u64 {
    if x.is_nan() { 0x7fc0_0000 } else { x.to_bits() as u64 }
}

fn bits64(x: f64) -> u64 {
    if x.is_nan() { 0x7ff8_0000_0000_0000 } else { x.to_bits() }
}

pub fn math(f: u64, xs: &[u8], out: &mut [u8]) -> i32 {
    let n = xs.len() / 8;
    none_if!(f > 16 || n == 0 || n > 1 << 22 || xs.len() != 8 * n || (f == 13 && n % 2 == 1));
    let m = if f == 13 { n / 2 } else { n };
    fits!(out, 8 * m);
    for (i, o) in out.chunks_exact_mut(8).take(m).enumerate() {
        let q = u64_at(xs, if f == 13 { 16 * i } else { 8 * i });
        let (a, b, d) = (f32::from_bits(q as u32), f32::from_bits((q >> 32) as u32), f64::from_bits(q));
        let y = match f {
            0 => bits32(a.round()),
            1 => bits32(a.floor()),
            2 => bits32(a.ceil()),
            3 => bits32(a.sqrt()),
            4 => a as i64 as u64,
            5 => a as usize as u64,
            6 => a as u8 as u64,
            7 => bits32(q as i64 as f32),
            8 => bits32(d as f32),
            9 => bits64(d.sqrt()),
            10 => bits32(a.min(b)),
            11 => bits32(a.max(b)),
            12 => (a.total_cmp(&b) as i8 + 1) as u64,
            13 => bits64(d.max(f64::from_bits(u64_at(xs, 16 * i + 8)))),
            14 => bits32(a.exp()),
            15 => bits64(d.cos()),
            _ => bits64(d.sin()),
        };
        o.copy_from_slice(&y.to_le_bytes());
    }
    (8 * m) as i32
}

pub fn hide(rgba: &[u8], w: u64, h: u64, k: &[u8], out: &mut [u8]) -> i32 {
    let k = some!(key(k));
    none_if!(!size_ok(w, h) || rgba.len() as u64 != 4 * w * h);
    if w >= 16 && h >= 16 {
        let f = SIDE as f32 / w.max(h) as f32;
        let (sw, sh) = (scaled(w, f), scaled(h, f));
        none_if!(sw.min(sh) < 64);
        fits!(out, 16 + 4 * sw * sh);
    }
    let mut f = Frame::new();
    let r = hidden::hide(rgba, w as usize, h as usize, &k);
    f.u32(r.is_some() as u32);
    if let Some(x) = r {
        f.u32(x.step as u32).u32(x.width as u32).u32(x.height as u32).raw(&x.rgba);
    }
    give(f, out)
}

pub fn embed_checked(rgba: &[u8], w: u64, h: u64, k: &[u8], p: &[u8], margin: u64, out: &mut [u8]) -> i32 {
    let k = some!(key(k));
    let p = some!(params(p));
    let margin = some!(scalar(margin));
    none_if!(!size_ok(w, h) || w < 64 || h < 64 || rgba.len() as u64 != 4 * w * h);
    fits!(out, 12 + 4 * w * h);
    let mut f = Frame::new();
    let r = hidden::embed_checked(rgba, w as usize, h as usize, &k, &p, margin);
    f.u32(r.is_some() as u32);
    if let Some((px, step, worst)) = r {
        f.u32(step as u32).f32(worst).raw(&px);
    }
    give(f, out)
}
