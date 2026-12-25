//! Seal and open, Blood against Rust, at 64 B, 1 KiB, 64 KiB and 1 MiB.
//! Each run times both sides one after the other on the same buffers; the
//! figure is the median of VX_RUNS runs (default 15).
//!
//! Both sides do what Vulti does per message: a key and a 24-byte nonce in,
//! HChaCha20, ChaCha20-Poly1305, nonce ‖ ciphertext ‖ tag out. The Blood
//! side is called through its C functions, the Rust side directly.

use std::hint::black_box;
use std::time::Instant;
use vx_xchacha::{blood, rust, Rng};

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

fn time(iters: u64, mut f: impl FnMut()) -> f64 {
    let t = Instant::now();
    for _ in 0..iters {
        f();
    }
    t.elapsed().as_nanos() as f64 / iters as f64
}

fn main() {
    let runs: usize = std::env::var("VX_RUNS").map_or(15, |v| v.parse().unwrap());
    let mut rng = Rng::new(7);
    let key: [u8; 32] = rng.bytes(32).try_into().unwrap();
    let nonce: [u8; 24] = rng.bytes(24).try_into().unwrap();
    let aad = rng.bytes(20);
    println!("median of {runs} runs; ns per call, MiB/s in brackets");
    println!("| size | op | Blood | Rust | Blood/Rust time |");
    println!("|---|---|---|---|---|");
    for n in [64usize, 1024, 65536, 1048576] {
        let plain = rng.bytes(n);
        let mut sealed = vec![0u8; n + 40];
        let mut out = vec![0u8; n + 40];
        let mut room = vec![0u8; n];
        rust::seal(&key, &nonce, &aad, &plain, &mut sealed);
        // About 60 ms a timing, at least 20 calls.
        let iters = (60_000_000 / (n as u64 * 2 + 400)).max(20);
        // Warm both.
        for _ in 0..3 {
            blood::seal(&key, &nonce, &aad, &plain, &mut out);
            rust::seal(&key, &nonce, &aad, &plain, &mut out);
            blood::open(&key, &aad, &sealed, &mut room);
            rust::open(&key, &aad, &sealed, &mut room);
        }
        let (mut bs, mut rs, mut bo, mut ro) = (vec![], vec![], vec![], vec![]);
        for _ in 0..runs {
            bs.push(time(iters, || {
                black_box(blood::seal(black_box(&key), &nonce, &aad, black_box(&plain), &mut out));
            }));
            assert!(out == sealed);
            rs.push(time(iters, || {
                black_box(rust::seal(black_box(&key), &nonce, &aad, black_box(&plain), &mut out));
            }));
            bo.push(time(iters, || {
                black_box(blood::open(black_box(&key), &aad, black_box(&sealed), &mut room));
            }));
            assert!(room == plain);
            ro.push(time(iters, || {
                black_box(rust::open(black_box(&key), &aad, black_box(&sealed), &mut room));
            }));
        }
        let mib = |ns: f64| n as f64 / (1024.0 * 1024.0) / (ns / 1e9);
        for (op, b, r) in [("seal", median(bs), median(rs)), ("open", median(bo), median(ro))] {
            println!("| {n} | {op} | {b:.0} ns ({:.0}) | {r:.0} ns ({:.0}) | {:.2} |", mib(b), mib(r), b / r);
        }
    }
    // HKDF to 32 bytes and HChaCha20 alone.
    let ikm = rng.bytes(32);
    let nonce16 = [3u8; 16];
    let (mut hb, mut hr, mut cb, mut cr) = (vec![], vec![], vec![], vec![]);
    let mut okm = [0u8; 32];
    for _ in 0..runs {
        hb.push(time(100_000, || {
            black_box(blood::hkdf(b"", black_box(&ikm), b"vulti/author-key/v3", &mut okm));
        }));
        hr.push(time(100_000, || {
            black_box(rust::hkdf(b"", black_box(&ikm), b"vulti/author-key/v3", &mut okm));
        }));
        cb.push(time(200_000, || {
            black_box(blood::hchacha20(black_box(&key), &nonce16, &mut okm));
        }));
        cr.push(time(200_000, || {
            rust::hchacha20(black_box(&key), &nonce16, &mut okm);
            black_box(&okm);
        }));
    }
    // The C call alone: refused for the length of the key, before any work.
    let refused = median((0..runs).map(|_| time(200_000, || {
        assert!(blood::hchacha20(black_box(&key[..31]), &nonce16, &mut okm) < 0);
    })).collect());
    let (hb, hr, cb, cr) = (median(hb), median(hr), median(cb), median(cr));
    println!("| 32 out | hkdf | {hb:.0} ns | {hr:.0} ns | {:.2} |", hb / hr);
    println!("| 32 out | hchacha20 | {cb:.0} ns | {cr:.0} ns | {:.2} |", cb / cr);
    println!("| 32 out | of which the C call alone | {refused:.0} ns | — | {:.2} without it |", (cb - refused) / cr);
}
