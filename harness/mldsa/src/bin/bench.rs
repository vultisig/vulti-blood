//! Key generation, signing and verification, Blood against libcrux, for
//! the parameter set the Blood library was built for. Each run times both
//! sides one after the other on the same inputs; the figure is the median
//! of VD_RUNS runs (default 15). Signing time depends on how many attempts
//! the rejection loop takes, so each run signs the same 200 messages (with
//! the same randomness) on both sides and reports the mean per signature.
//!
//! The Blood side is called through its C functions, the Rust side through
//! the entry points Vulti's core calls.

use std::hint::black_box;
use std::time::Instant;
use vd_mldsa::{blood, params, rust, Rng, OK};

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

fn main() {
    let p = params();
    let runs: usize = std::env::var("VD_RUNS").map_or(15, |v| v.parse().unwrap());
    let mut rng = Rng::new(11);
    const N: usize = 200;
    let seeds: Vec<[u8; 32]> = (0..N).map(|_| rng.arr32()).collect();
    let (mut pk, mut sk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    rust::keygen(&p, seeds[0], &mut pk, &mut sk);
    let msgs: Vec<Vec<u8>> = (0..N).map(|_| rng.bytes(64)).collect();
    let rnds: Vec<[u8; 32]> = (0..N).map(|_| rng.arr32()).collect();
    let ctx = b"vulti/id/v3";
    let mut sigs = vec![vec![0u8; p.sig_len]; N];
    for i in 0..N {
        assert_eq!(rust::sign(&p, &sk, &msgs[i], ctx, rnds[i], &mut sigs[i]), OK);
    }
    let mut sig = vec![0u8; p.sig_len];
    let (mut opk, mut osk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);

    let mut t = [(); 6].map(|_| Vec::new());
    for run in 0..runs + 1 {
        let mut ns = [0f64; 6];
        let s = Instant::now();
        for seed in &seeds {
            black_box(blood::keygen(black_box(seed), &mut opk, &mut osk));
        }
        ns[0] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for seed in &seeds {
            rust::keygen(&p, black_box(*seed), &mut opk, &mut osk);
            black_box(&opk);
        }
        ns[1] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for i in 0..N {
            black_box(blood::sign(black_box(&sk), &msgs[i], ctx, &rnds[i], &mut sig));
        }
        ns[2] = s.elapsed().as_nanos() as f64 / N as f64;
        assert!(sig == sigs[N - 1]);
        let s = Instant::now();
        for i in 0..N {
            black_box(rust::sign(&p, black_box(&sk), &msgs[i], ctx, rnds[i], &mut sig));
        }
        ns[3] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for i in 0..N {
            assert_eq!(blood::verify(black_box(&pk), &msgs[i], ctx, &sigs[i]), OK);
        }
        ns[4] = s.elapsed().as_nanos() as f64 / N as f64;
        let s = Instant::now();
        for i in 0..N {
            assert_eq!(rust::verify(&p, black_box(&pk), &msgs[i], ctx, &sigs[i]), OK);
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
    println!("{}: median of {runs} runs, each the mean of {N} calls; microseconds per call", p.name());
    println!("| operation | Blood | libcrux | Blood/libcrux time |");
    println!("|---|---|---|---|");
    for (i, op) in ["key generation", "sign (64-byte message)", "verify"].iter().enumerate() {
        let (b, r) = (m[2 * i], m[2 * i + 1]);
        println!("| {op} | {:.1} | {:.1} | {:.2} |", b / 1e3, r / 1e3, b / r);
    }
}
