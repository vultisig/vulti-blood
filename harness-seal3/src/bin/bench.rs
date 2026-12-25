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

/// How many sets of inputs each operation goes round, a different one each call.
const SETS: usize = 64;

fn main() {
    let mut rng = Rng::new(7);
    let aad = b"vulti/entry/v3";
    let sets: Vec<_> = (0..SETS).map(|_| {
        let mut k = rng.bytes(112);
        k[0] &= 0x7f;
        let pk = rust::public(&k, false).unwrap();
        let mut random = rng.bytes(48 + 32);
        random[0] &= 0x7f;
        let plains: Vec<Vec<u8>> = [32usize, 1024, 65536].iter().map(|&n| rng.bytes(n)).collect();
        let sealed: Vec<Vec<u8>> = plains.iter().map(|p| rust::seal(&pk, aad, p, &random).0.unwrap()).collect();
        (k, pk, random, plains, sealed)
    }).collect();
    let (mut ib, mut ir) = (0usize, 0usize);
    let mut nb = || { ib = (ib + 1) % SETS; &sets[ib] };
    let mut nr = || { ir = (ir + 1) % SETS; &sets[ir] };
    println!("{SETS} sets of inputs, a different one each call\n");
    println!("| operation | Blood µs, fastest | Rust µs, fastest | Blood / Rust | Blood µs, median | Rust µs, median | Blood / Rust |\n|---|---|---|---|---|---|---|");
    row("HybridSecret::public", 100, || drop(blood::public(&nb().0, false)), || drop(rust::public(&nr().0, false)));
    row("HybridPublic::from_bytes, to_bytes", 1000, || drop(blood::public_read(&nb().1)), || drop(rust::public_read(&nr().1)));
    for (i, len) in [32usize, 1024, 65536].iter().enumerate() {
        row(&format!("seal, {len} bytes"), 100, || { let s = nb(); drop(blood::seal(&s.1, aad, &s.3[i], &s.2)) }, || { let s = nr(); drop(rust::seal(&s.1, aad, &s.3[i], &s.2)) });
        row(&format!("open, {len} bytes"), 100, || { let s = nb(); drop(blood::open(&s.0, aad, &s.4[i])) }, || { let s = nr(); drop(rust::open(&s.0, aad, &s.4[i])) });
    }
}
