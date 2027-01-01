//! `hide` tells its reader where each damage leaves the tile
//! (blood/picture_key/told.blood). Here every strength is read both ways on
//! the same damaged pictures: the free reader, as the reference has it, and
//! the told one.
//!
//! `VB_TOLD_PAIRS` (default 4) pictures and keys from number `VB_TOLD_FROM`
//! (default 0): the 12 gallery pictures and 6 kinds of made-up photo in turn,
//! in 5 shapes (90 pairs: each in each). Every `VB_TOLD_WHOLE`th (default 2) is also hidden whole by the
//! reference and by Blood, and the pictures compared byte for byte.
//!
//! Never allowed: a strength weaker than the free reader chose, or a read that
//! holds told and not free, or with another strength. A stronger one is
//! printed, and fails the test past `VB_TOLD_STRONGER` (default 0).

use vb_kit::Rng;
use vb_picture_key::api::{Blood, Case, Direct, Seam};
use vb_picture_key::gen::{self, Kind};
use vb_picture_key::picture::hidden;

const NONE: u32 = u32::MAX;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect(name))
}

fn hash(x: i64, y: i64, s: u32) -> f32 {
    let mut h = (x as u32).wrapping_mul(374_761_393)
        ^ (y as u32).wrapping_mul(668_265_263).rotate_left(7)
        ^ s.wrapping_mul(2_246_822_519);
    h = (h ^ (h >> 13)).wrapping_mul(1_274_126_177);
    ((h ^ (h >> 16)) & 0xff_ffff) as f32 / 16_777_216.0
}

fn smooth(x: f32, y: f32, s: u32) -> f32 {
    let (i, j) = (x.floor(), y.floor());
    let ease = |t: f32| t * t * (3.0 - 2.0 * t);
    let (a, b, i, j) = (ease(x - i), ease(y - j), i as i64, j as i64);
    let row = |j| hash(i, j, s) * (1.0 - a) + hash(i + 1, j, s) * a;
    row(j) * (1.0 - b) + row(j + 1) * b
}

/// Noise of `octaves` sizes, each `keep` as strong as the one before: 0 to 1.
fn cloud(x: f32, y: f32, s: u32, octaves: u32, keep: f32) -> f32 {
    let (mut v, mut a, mut all, mut by) = (0.0, 1.0, 0.0, 1.0);
    for i in 0..octaves {
        v += a * smooth(x * by, y * by, s + i);
        all += a;
        a *= keep;
        by *= 2.0;
    }
    v / all
}

const PHOTOS: [&str; 6] = ["clouds", "a page of text", "bricks", "a night with lights", "leaves", "sky and field"];

/// A photo such as people have, made up.
fn photo(kind: usize, w: usize, h: usize, seed: u64) -> Vec<u8> {
    let s = (seed as u32).wrapping_mul(131) + kind as u32 * 17;
    let size = 9.0 + 40.0 * hash(1, 2, s);
    let lights: Vec<[f32; 3]> = (0..25)
        .map(|k| [hash(k, 1, s), 0.75 * hash(k, 2, s), (0.002 + 0.02 * hash(k, 3, s)).powi(2)])
        .collect();
    let mut out = Vec::with_capacity(4 * w * h);
    for y in 0..h {
        for x in 0..w {
            let (xf, yf) = (x as f32, y as f32);
            let (u, v) = (xf / w as f32, yf / h as f32);
            let (mut f, warm) = match kind {
                0 => (0.15 + 0.7 * cloud(4.0 * u, 4.0 * v, s, 8, 0.55), cloud(3.0 * u, 3.0 * v, s + 50, 4, 0.5)),
                1 => {
                    let (line, c, q) = ((yf / size) as i64, ((xf - 60.0) / (0.55 * size)) as i64, yf % size / size);
                    let ink = x > 60 && x + 60 < w && q > 0.2 && q < 0.75 && hash(c, line, s) > 0.18
                        && hash(x as i64 / 3, y as i64 / 3, s + 9) > 0.45;
                    (if ink { 0.12 } else { 0.93 - 0.05 * u }, 0.5)
                }
                2 => {
                    let (bh, bw) = (1.3 * size, 3.1 * size);
                    let r = (yf / bh) as i64;
                    let at = xf + (r & 1) as f32 * bw / 2.0;
                    let joint = yf % bh < 3.0 || at % bw < 3.0;
                    let base = if joint { 0.75 } else { 0.35 + 0.25 * hash((at / bw) as i64, r, s) };
                    (base + 0.15 * (cloud(30.0 * u, 30.0 * v, s, 4, 0.6) - 0.5), 0.7)
                }
                3 => {
                    let mut f = 0.04 + 0.1 * cloud(5.0 * u, 5.0 * v, s, 5, 0.5);
                    for [lx, ly, r2] in &lights {
                        f += 0.8 * (-((u - lx).powi(2) + (v - ly).powi(2)) / r2).exp();
                    }
                    (f, 0.5)
                }
                4 => (1.1 * cloud(40.0 * u, 40.0 * v, s, 6, 0.85).powf(1.5), 0.3),
                _ if v < 0.4 => (0.85 - 0.4 * v, 0.2),
                _ => (0.3 + 0.35 * cloud(12.0 * u, 25.0 * v, s, 7, 0.6), 0.6),
            };
            f += 0.02 * (hash(x as i64, y as i64, s + 77) - 0.5);
            for c in [f * (0.8 + 0.4 * warm), f, f * (1.2 - 0.4 * warm)] {
                out.push((c.clamp(0.0, 1.0) * 255.0 + 0.5) as u8);
            }
            out.push(255);
        }
    }
    out
}

type Told = unsafe extern "C" fn(*const u8, usize, u64, u64, *const u8, usize, *mut u8, usize) -> i32;

#[test]
fn a_told_reader_chooses_as_the_free_one() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let told: Told = unsafe { blood.lib.sym("vb_picture_key_told") }.unwrap();
    let (from, pairs, whole) = (env("VB_TOLD_FROM", 0), env("VB_TOLD_PAIRS", 4), env("VB_TOLD_WHOLE", 2).max(1));
    let (mut reads, mut same, mut none, mut wholes) = (0, 0, 0, 0);
    let (mut weaker, mut stronger) = (vec![], vec![]);
    let mut steps = [0u32; 32];
    for i in from..from + pairs {
        // 5 is no factor of 18: a few pairs are of every sort already.
        let sort = (i * 5 % 18) as usize;
        let (w, h) = [(2048, 1536), (1080, 1920), (1000, 1000), (1600, 900), (1536, 2048)][i as usize % 5];
        let (name, px) = match sort {
            0..12 => (format!("gallery {sort}"), gen::picture(Kind::Gallery(sort), w, h, 0)),
            _ => (PHOTOS[sort - 12].to_string(), photo(sort - 12, w, h, i)),
        };
        let k: [u8; 16] = Rng::new(i ^ 0x746f_6c64).bytes(16).try_into().unwrap();
        let out = blood.lib.call(|p, cap| unsafe {
            told(px.as_ptr(), px.len(), w as u64, h as u64, k.as_ptr(), 16, p, cap)
        });
        assert!(blood.lib.take_trap().is_none(), "{i}: trapped");
        let out: Vec<u32> = out
            .bytes()
            .unwrap_or_else(|| panic!("{i}: {name} refused, or another print on the paper kept"))
            .chunks_exact(4)
            .map(|b| u32::from_le_bytes(b.try_into().unwrap()))
            .collect();
        let (a, b) = (out[0], out[1]);
        let what = format!("pair {i}, {name}, {w}x{h}: free try {}, told try {}", a as i32, b as i32);
        for r in out[2..].chunks_exact(4) {
            let (f, t) = (f32::from_bits(r[2]), f32::from_bits(r[3]));
            if r[2] == NONE || r[3] == NONE {
                continue;
            }
            reads += 1;
            let good = hidden::MARGIN;
            if t >= good && r[2] != r[3] {
                weaker.push(format!("{what}: try {} damage {} reads {t} told and {f} free", r[0], r[1]));
            } else if f >= good && t < good {
                println!("{what}: try {} damage {} reads {f} free and {t} told", r[0], r[1]);
            }
        }
        match a.cmp(&b) {
            std::cmp::Ordering::Equal => same += 1,
            std::cmp::Ordering::Less => stronger.push(what),
            std::cmp::Ordering::Greater => weaker.push(what),
        }
        if a == NONE { none += 1 } else { steps[a as usize] += 1 }
        if i % whole == 0 {
            let c = Case::new("hide", vec![px, k.to_vec()], vec![w as u64, h as u64]);
            let (x, y) = (Direct.run(&c), blood.run(&c));
            assert!(x == y || a != b, "pair {i}, {name}, {w}x{h}: hide gives another picture than the reference");
            wholes += 1;
        }
    }
    println!(
        "{pairs} pairs from {from}: {same} the same strength, {} stronger, {} weaker; {none} hold no key; {reads} damaged \
         pictures read both ways; {wholes} hidden whole by the reference too; tries chosen {:?}",
        stronger.len(), weaker.len(), &steps[..15]
    );
    for s in stronger.iter().chain(&weaker) {
        println!("  {s}");
    }
    assert!(weaker.is_empty(), "weaker than the free reader");
    assert!(stronger.len() as u64 <= env("VB_TOLD_STRONGER", 0), "stronger than the free reader");
}
