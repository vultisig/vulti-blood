//! public(), sign and verify: the Blood port against the Rust module, in
//! the same shapes (a seed or a public key in, as bytes). Each run times
//! both sides one after the other on the same inputs; the figure is the
//! median of VQ_RUNS runs (default 15), each the mean of 200 calls. Signing
//! time depends on how many attempts the rejection loop takes, so both
//! sides sign the same 200 messages with the same randomness.
//!
//! Both sides make the key pair again from the seed in `public` and in
//! every signature, so the first row is also the cost of that inside the
//! second.

use std::hint::black_box;
use std::time::Instant;
use vq_pqid::{blood, rust, Rng, OK, PUBLIC_LEN, SIG_LEN};

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

fn main() {
    let runs: usize = std::env::var("VQ_RUNS").map_or(15, |v| v.parse().unwrap());
    let mut rng = Rng::new(11);
    const N: usize = 200;
    let seeds: Vec<[u8; 32]> = (0..N).map(|_| rng.arr32()).collect();
    let msgs: Vec<Vec<u8>> = (0..N).map(|_| rng.bytes(64)).collect();
    let rnds: Vec<[u8; 32]> = (0..N).map(|_| rng.arr32()).collect();
    let mut pks = vec![vec![0u8; PUBLIC_LEN]; N];
    let mut sigs = vec![vec![0u8; SIG_LEN]; N];
    for i in 0..N {
        assert_eq!(rust::public(&seeds[i], &mut pks[i]), OK);
        assert_eq!(rust::sign(&seeds[i], &msgs[i], &rnds[i], &mut sigs[i]), OK);
    }
    let mut pk = vec![0u8; PUBLIC_LEN];
    let mut sig = vec![0u8; SIG_LEN];

    let mut t = [(); 6].map(|_| Vec::new());
    for run in 0..runs + 1 {
        let mut ns = [0f64; 6];
        let s = Instant::now();
        for seed in &seeds {
            black_box(blood::public(black_box(seed), &mut pk));
        }
        ns[0] = s.elapsed().as_nanos() as f64 / N as f64;
        assert!(pk == pks[N - 1]);
        let s = Instant::now();
        for seed in &seeds {
            black_box(rust::public(black_box(seed), &mut pk));
        }
        ns[1] = s.elapsed().as_nanos() as f64 / N as f64;
        // The randomness is wiped by the Blood side: a copy for each call,
        // made outside the clock.
        let mut mine = rnds.clone();
        let s = Instant::now();
        for i in 0..N {
            black_box(blood::sign(black_box(&seeds[i]), &msgs[i], &mut mine[i], &mut sig));
        }
        ns[2] = s.elapsed().as_nanos() as f64 / N as f64;
        assert!(sig == sigs[N - 1]);
        let s = Instant::now();
        for i in 0..N {
            black_box(rust::sign(black_box(&seeds[i]), &msgs[i], &rnds[i], &mut sig));
        }
        ns[3] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for i in 0..N {
            assert_eq!(blood::verify(black_box(&pks[i]), &msgs[i], &sigs[i]), OK);
        }
        ns[4] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for i in 0..N {
            assert_eq!(rust::verify(black_box(&pks[i]), &msgs[i], &sigs[i]), OK);
        }
        ns[5] = s.elapsed().as_nanos() as f64 / N as f64;
        // The first run warms both.
        if run > 0 {
            for i in 0..6 {
                t[i].push(ns[i]);
            }
        }
    }
    let m: Vec<f64> = t.into_iter().map(median).collect();
    println!("median of {runs} runs, each the mean of {N} calls; microseconds per call");
    println!("| operation | Blood | Rust | Blood/Rust time |");
    println!("|---|---|---|---|");
    for (i, op) in ["public()", "sign (64-byte message)", "verify"].iter().enumerate() {
        let (b, r) = (m[2 * i], m[2 * i + 1]);
        println!("| {op} | {:.1} | {:.1} | {:.2} |", b / 1e3, r / 1e3, b / r);
    }
    println!(
        "making the key pair again is {:.0}% of a Blood signature, {:.0}% of a Rust one",
        100.0 * m[0] / m[2],
        100.0 * m[1] / m[3]
    );
}
