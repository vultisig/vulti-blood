//! Speed of blood/vault3 against vulti-core's vault3.rs, same machine, same
//! calls:
//!     cargo run --offline --release --bin bench
//! The two sides take turns, 41 batches each, so that a slow spell of the
//! machine falls on both. Both the fastest batch and the median are given.

use std::time::Instant;
use vk3_vault3::*;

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
    let (m, mut k, mut x, mut r) = (rng.bytes(32), rng.bytes(32), rng.bytes(48), rng.bytes(48));
    k[0] &= 0x7f;
    x[0] &= 0x7f;
    r[0] &= 0x7f;
    let group = rust::base(&x);
    let w = rust::wrap(&m, &group, &k, &r).0.unwrap();
    let x_r = rust::times(&x, &w[1..50]);
    println!("| operation | Blood µs, fastest | Rust µs, fastest | Blood / Rust | Blood µs, median | Rust µs, median | Blood / Rust |\n|---|---|---|---|---|---|---|");
    row("Keys::from_m and public", 60, || drop(blood::keys(Some(&m), &[], &k, 0)), || drop(rust::keys(Some(&m), &[], &k, 0)));
    row("the same and decoy", 60, || drop(blood::keys(Some(&m), &[], &k, 1)), || drop(rust::keys(Some(&m), &[], &k, 1)));
    row("wrap", 100, || drop(blood::wrap(&m, &group, &k, &r)), || drop(rust::wrap(&m, &group, &k, &r)));
    row("challenge", 1000, || drop(blood::challenge(&w)), || drop(rust::challenge(&w)));
    row("unwrap", 500, || drop(blood::unwrap(&w, &x_r, &k, &group)), || drop(rust::unwrap(&w, &x_r, &k, &group)));
}
