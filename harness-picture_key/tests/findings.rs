//! What the port turned up in the reference, shown on it (and that Blood
//! does the same). Slow ones are ignored:
//! `cargo test --release -p vb-picture_key --test findings -- --ignored --nocapture`

use std::time::Instant;
use vb_picture_key::api::{Blood, Case, Direct, Seam};
use vb_picture_key::gen;
use vb_picture_key::picture::hidden::{self, DEFAULT};

/// A mark whose pilot is perfect and whose data is no key: every lattice,
/// way and map was tried to the end (15.2 s at 1.25 px a cell). Now until the
/// budget is spent.
#[test]
#[ignore]
fn a_mark_that_never_decodes_is_given_up_on() {
    let blood = Blood::load_or_skip();
    for cell in [1.25f32, 1.6, 2.5, 5.0, 10.0] {
        let g = gen::undecodable(2048, 2048, cell);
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

/// 2^31 x 2^33 x 4 is 0 in 64 bits, the length of an empty slice: it used to
/// pass for a picture.
#[test]
fn an_empty_picture_of_a_huge_size() {
    assert!(hidden::find(&[], 1 << 31, 1 << 33).is_none());
    assert!(hidden::hide(&[], 1 << 31, 1 << 33, &gen::key(1)).is_none());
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
