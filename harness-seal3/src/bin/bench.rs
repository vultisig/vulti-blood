//! Speed of blood/seal3 against vulti-core, same machine, same calls:
//!     cargo run --offline --release --bin bench
//! The two sides take turns, 41 batches each, so that a slow spell of the
//! machine falls on both. Both the fastest batch and the median are given.

use std::time::Instant;
use vs3_seal3::*;

const BATCHES: usize = 41;

/// Microseconds per call of one batch.
fn batch(n: u32, f: &mut impl FnMut()) -> f64 {
    let t = Instant::now();
    for _ in 0..n {
        f();
    }
    t.elapsed().as_secs_f64() * 1e6 / n as f64
}

/// `n` calls in all, or so.
fn row(name: &str, n: u32, mut b: impl FnMut(), mut r: impl FnMut()) {
    let n = (n / 10).max(1);
    let (mut tb, mut tr) = (vec![], vec![]);
    for _ in 0..BATCHES {
        tb.push(batch(n, &mut b));
        tr.push(batch(n, &mut r));
    }
    tb.sort_by(f64::total_cmp);
    tr.sort_by(f64::total_cmp);
    let m = BATCHES / 2;
    println!("| {name} | {:.2} | {:.2} | {:.2} | {:.2} | {:.2} | {:.2} |", tb[0], tr[0], tb[0] / tr[0], tb[m], tr[m], tb[m] / tr[m]);
}

fn main() {
    let mut rng = Rng::new(7);
    let mut k = rng.bytes(112);
    k[0] &= 0x7f;
    let pk = rust::public(&k, false).unwrap();
    let mut random = rng.bytes(48 + 32);
    random[0] &= 0x7f;
    let mut made_of = rng.bytes(64 + 48);
    made_of[64] &= 0x7f;
    let aad = b"vulti/entry/v3";
    println!("| operation | Blood µs, fastest | Rust µs, fastest | Blood / Rust | Blood µs, median | Rust µs, median | Blood / Rust |\n|---|---|---|---|---|---|---|");
    row("HybridSecret::public", 100, || drop(blood::public(&k, false)), || drop(rust::public(&k, false)));
    row("HybridPublic::from_bytes, to_bytes", 1000, || drop(blood::public_read(&pk)), || drop(rust::public_read(&pk)));
    for len in [32usize, 1024, 65536] {
        let plain = rng.bytes(len);
        let sealed = rust::seal(&pk, aad, &plain, &random).0.unwrap();
        row(&format!("seal, {len} bytes"), 100, || drop(blood::seal(&pk, aad, &plain, &random)), || drop(rust::seal(&pk, aad, &plain, &random)));
        row(&format!("open, {len} bytes"), 100, || drop(blood::open(&k, aad, &sealed)), || drop(rust::open(&k, aad, &sealed)));
    }
}
