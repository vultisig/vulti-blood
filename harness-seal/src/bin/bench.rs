//! Speed of blood/seal against vulti-core, same machine, same calls:
//!     cargo run --offline --release --bin bench
//! The two sides take turns, 41 batches each, so that a slow spell of the
//! machine falls on both. Both the fastest batch and the median are given.

use std::time::Instant;
use vs_seal::*;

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
    let mut sk = rng.bytes(32);
    sk[0] &= 0x7f;
    let pk = rust::public_of_secret(&sk).unwrap();
    let mut random = rng.bytes(32 * 8);
    for c in random.chunks_mut(32) {
        c[0] &= 0x7f;
    }
    let aad = b"vulti/share/v1";
    println!("| operation | Blood µs, fastest | Rust µs, fastest | Blood / Rust | Blood µs, median | Rust µs, median | Blood / Rust |\n|---|---|---|---|---|---|---|");
    for len in [32usize, 1024, 65536] {
        let plain = rng.bytes(len);
        let sealed = rust::seal(&pk, aad, &plain, &random).0.unwrap();
        let x = rust::ecdh_x(&sk, &sealed[..33]).unwrap();
        let n = if len > 10000 { 200 } else { 400 };
        row(&format!("seal, {len} bytes"), n, || drop(blood::seal(&pk, aad, &plain, &random)), || drop(rust::seal(&pk, aad, &plain, &random)));
        row(&format!("open_with_secret, {len} bytes"), n, || drop(blood::open_secret(&sk, aad, &sealed)), || drop(rust::open_secret(&sk, aad, &sealed)));
        row(&format!("open_with_x, {len} bytes"), n * 4, || drop(blood::open_x(&x, &pk, aad, &sealed)), || drop(rust::open_x(&x, &pk, aad, &sealed)));
    }
    let sealed = rust::seal(&pk, aad, b"", &random).0.unwrap();
    row("ephemeral_of", 2000, || drop(blood::ephemeral(&sealed)), || drop(rust::ephemeral(&sealed)));
    row("Scalar::random", 20000, || drop(blood::random_scalar(&random)), || drop(rust::random_scalar(&random)));
    row("deal, 2 of 3", 20000, || drop(blood::deal(&sk, 2, &[1, 2, 3], &random)), || drop(rust::deal(&sk, 2, &[1, 2, 3], &random)));
    row("deal, 3 of 5", 20000, || drop(blood::deal(&sk, 3, &[1, 2, 3, 4, 5], &random)), || drop(rust::deal(&sk, 3, &[1, 2, 3, 4, 5], &random)));
    row(
        "reshare_part, 2 of 3 to 2 of 4",
        5000,
        || drop(blood::reshare_part(1, &sk, &[1, 3], 2, &[1, 2, 3, 4], &random)),
        || drop(rust::reshare_part(1, &sk, &[1, 3], 2, &[1, 2, 3, 4], &random)),
    );
    let shares = rust::deal(&sk, 2, &[1, 2, 3], &random).0.unwrap();
    row("interpolate, 2 shares", 5000, || drop(blood::interpolate(&shares[..66])), || drop(rust::interpolate(&shares[..66])));
    row("sum, 2 parts", 50000, || drop(blood::sum(&shares[1..65])), || drop(rust::sum(&shares[1..65])));
    // The small operations again, 200 at a time inside each library: without
    // the exports, the generators and the reading and writing of bytes.
    let s = [&sk[..], &random[..32]].concat();
    println!("\nInside the libraries:");
    for (name, op, t, ids) in [
        ("Scalar::random", 0, 2, &[1u8, 2][..]),
        ("deal, 2 of 3", 1, 2, &[1, 2, 3]),
        ("deal, 3 of 5", 1, 3, &[1, 2, 3, 4, 5]),
        ("reshare_part, 2 of 3 to 2 of 4", 2, 2, &[1, 2, 3, 4]),
        ("interpolate, 2 shares", 3, 2, &[1, 2]),
        ("sum, 2 parts", 4, 2, &[1, 2]),
    ] {
        const N: u32 = 200;
        let (b, r) = (blood::repeat(op, N, t, &s, ids), rust::repeat(op, N, t, &s, ids));
        assert!(b.is_ok() && b == r, "{name}: the two sides differ");
        let per = |f: &mut dyn FnMut()| batch(5, &mut || f()) / N as f64 * 1000.0;
        let (mut tb, mut tr) = (vec![], vec![]);
        for _ in 0..BATCHES {
            tb.push(per(&mut || drop(blood::repeat(op, N, t, &s, ids))));
            tr.push(per(&mut || drop(rust::repeat(op, N, t, &s, ids))));
        }
        tb.sort_by(f64::total_cmp);
        tr.sort_by(f64::total_cmp);
        let m = BATCHES / 2;
        println!("| {name} (ns) | {:.1} | {:.1} | {:.2} | {:.1} | {:.1} | {:.2} |", tb[0], tr[0], tb[0] / tr[0], tb[m], tr[m], tb[m] / tr[m]);
    }
}
