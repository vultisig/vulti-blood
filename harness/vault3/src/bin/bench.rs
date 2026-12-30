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

/// How many sets of inputs each operation goes round, a different one each call.
const SETS: usize = 64;

fn main() {
    let mut rng = Rng::new(7);
    let sets: Vec<_> = (0..SETS).map(|_| {
        let (m, mut k, mut x, mut r) = (rng.bytes(32), rng.bytes(32), rng.bytes(48), rng.bytes(48));
        k[0] &= 0x7f;
        x[0] &= 0x7f;
        r[0] &= 0x7f;
        let group = rust::base(&x);
        let w = rust::wrap(&m, &group, &k, &r).0.unwrap();
        let x_r = rust::times(&x, &w[1..50]);
        (m, k, r, group, w, x_r)
    }).collect();
    let (mut ib, mut ir) = (0usize, 0usize);
    let mut nb = || { ib = (ib + 1) % SETS; &sets[ib] };
    let mut nr = || { ir = (ir + 1) % SETS; &sets[ir] };
    println!("{SETS} sets of inputs, a different one each call\n");
    println!("| operation | Blood µs, fastest | Rust µs, fastest | Blood / Rust | Blood µs, median | Rust µs, median | Blood / Rust |\n|---|---|---|---|---|---|---|");
    row("Keys::from_m and public", 60, || { let (m, k, ..) = nb(); drop(blood::keys(Some(m), &[], k, 0)) }, || { let (m, k, ..) = nr(); drop(rust::keys(Some(m), &[], k, 0)) });
    row("the same and decoy", 60, || { let (m, k, ..) = nb(); drop(blood::keys(Some(m), &[], k, 1)) }, || { let (m, k, ..) = nr(); drop(rust::keys(Some(m), &[], k, 1)) });
    row("wrap", 100, || { let (m, k, r, g, ..) = nb(); drop(blood::wrap(m, g, k, r)) }, || { let (m, k, r, g, ..) = nr(); drop(rust::wrap(m, g, k, r)) });
    row("challenge", 1000, || { let s = nb(); drop(blood::challenge(&s.4)) }, || { let s = nr(); drop(rust::challenge(&s.4)) });
    row("unwrap", 500, || { let (_, k, _, g, w, x_r) = nb(); drop(blood::unwrap(w, x_r, k, g)) }, || { let (_, k, _, g, w, x_r) = nr(); drop(rust::unwrap(w, x_r, k, g)) });
}
