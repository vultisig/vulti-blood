//! Speed of blood/seal against vulti-core, same machine, same calls:
//!     cargo run --offline --release --bin bench
//! Each line is the median of 9 runs of the stated count.

use std::time::Instant;
use vs_seal::*;

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

/// Microseconds per call.
fn time(n: u32, mut f: impl FnMut()) -> f64 {
    median(
        (0..9)
            .map(|_| {
                let t = Instant::now();
                for _ in 0..n {
                    f();
                }
                t.elapsed().as_secs_f64() * 1e6 / n as f64
            })
            .collect(),
    )
}

fn row(name: &str, n: u32, b: impl FnMut(), r: impl FnMut()) {
    let (tb, tr) = (time(n, b), time(n, r));
    println!("| {name} | {tb:.1} | {tr:.1} | {:.1}x |", tb / tr);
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
    println!("| operation | Blood µs | Rust µs | Blood / Rust |\n|---|---|---|---|");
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
}
