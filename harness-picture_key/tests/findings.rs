//! What the port turned up in the reference, shown on it (and that Blood
//! does the same). Slow ones are ignored:
//! `cargo test --release -p vb-picture_key --test findings -- --ignored --nocapture`

use std::time::Instant;
use vb_kit::Rng;
use vb_picture_key::api::{Blood, Case, Direct, Seam};
use vb_picture_key::gen;
use vb_picture_key::picture::hidden::{self, image::Gray, probe, DEFAULT};

/// A tile of `coded` drawn at `cell` pixels a cell all over a grey picture.
fn drawn(w: usize, h: usize, cell: f32, coded: &[u8]) -> Gray {
    let n = 32usize;
    let t = probe::tile(n, coded, 0.3);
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

/// A mark whose pilot is perfect and whose data is no key: every lattice,
/// way and map is tried to the end. How long one such picture takes.
#[test]
#[ignore]
fn a_mark_that_never_decodes_takes_long() {
    let mut r = Rng::new(8);
    let coded: Vec<u8> = (0..probe::CODED).map(|_| r.below(2) as u8).collect();
    let blood = Blood::load_or_skip();
    for cell in [1.25f32, 1.6, 2.5, 5.0, 10.0] {
        let g = drawn(2048, 2048, cell, &coded);
        let c = Case::new("read_gray", vec![gen::image(&g), gen::params(&DEFAULT)], vec![]);
        let t = Instant::now();
        let a = Direct.run(&c);
        let rust = t.elapsed();
        let t = Instant::now();
        let b = blood.as_ref().map(|b| b.run(&c));
        assert!(b.is_none_or(|b| b == a));
        assert_eq!(a.bytes().map(<[u8]>::len), Some(4));
        println!("cell {cell} px: Rust {:.1} s, Blood {:.1} s", rust.as_secs_f32(), t.elapsed().as_secs_f32());
    }
}

/// `find` multiplies the caller's sizes unchecked: 2^31 x 2^33 x 4 is 0 in
/// 64 bits, the length of an empty slice.
#[test]
fn an_empty_picture_of_a_huge_size() {
    let hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(|_| {}));
    let r = std::panic::catch_unwind(|| hidden::find(&[], 1 << 31, 1 << 33).is_some());
    std::panic::set_hook(hook);
    println!("find(&[], 2^31, 2^33): {}", if r.is_err() { "panics" } else { "returns" });
}

/// The key a decoded message gives rests on 32 bits of check: a random
/// message passes one time in 2^32, and a read tries at most this many.
#[test]
fn how_many_messages_one_read_may_try() {
    let (lattices, ways, maps, scrambles) = (12u64, 3, 5, hidden::SCRAMBLES as u64);
    let tries = lattices * ways * maps * scrambles;
    assert_eq!(tries, 720);
    println!("at most {tries} checks a read: a wrong key in 1 of {:.1e} pictures", 2f64.powi(32) / tries as f64);
}
