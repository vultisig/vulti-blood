//! Each operation, Blood against Rust. Each run times both sides one after
//! the other on the same inputs; the figure is the median of VP_RUNS runs
//! (default 15). The Blood side is called through its C functions, the Rust
//! side through the same byte-level wrappers (src/lib.rs), so both pay for
//! decoding their inputs and encoding the answer.
//!
//! The last table is a timing spread, not a proof: one operation timed on
//! classes of secret inputs that a branch or a shortcut would tell apart.

use std::hint::black_box;
use std::time::Instant;
use vp_p256::*;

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

fn show(ns: f64) -> String {
    if ns >= 1000.0 { format!("{:.1} µs", ns / 1000.0) } else { format!("{ns:.0} ns") }
}

fn main() {
    let runs: usize = std::env::var("VP_RUNS").map_or(15, |v| v.parse().unwrap());
    let mut rng = Rng::new(7);
    let mut k: [u8; 32] = rng.bytes(32).try_into().unwrap();
    k[0] &= 0x7f;
    let mut k2: [u8; 32] = rng.bytes(32).try_into().unwrap();
    k2[0] &= 0x7f;
    let x: [u8; 32] = be_add(&rust::prime(), -12345);
    let y = k;
    let peer = rust::mul_base(&k2, 0).unwrap();
    let peer_c = rust::mul_base(&k2, COMPRESS).unwrap();
    let msg = rng.bytes(100);
    let sig = rust::sign(MSG_FIXED, &k, &msg).unwrap();
    let der = rust::sign(MSG_DER, &k, &msg).unwrap();
    let key = rust::mul_base(&k, 0).unwrap();
    let dst = b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_";

    type Op<'a> = (&'a str, u64, Box<dyn Fn() + 'a>, Box<dyn Fn() + 'a>);
    let ops: Vec<Op> = vec![
        ("field multiply", 200_000, Box::new(|| { black_box(blood::field(MUL, black_box(&x), &y)).ok(); }),
                                    Box::new(|| { black_box(rust::field(MUL, black_box(&x), &y)).ok(); })),
        ("field invert", 5_000, Box::new(|| { black_box(blood::field(INV, black_box(&x), &y)).ok(); }),
                                Box::new(|| { black_box(rust::field(INV, black_box(&x), &y)).ok(); })),
        ("field square root", 5_000, Box::new(|| { black_box(blood::field(SQRT, black_box(&x), &y)).ok(); }),
                                     Box::new(|| { black_box(rust::field(SQRT, black_box(&x), &y)).ok(); })),
        ("scalar multiply (mod n)", 200_000, Box::new(|| { black_box(blood::scalar(MUL, black_box(&k), &k2)).ok(); }),
                                             Box::new(|| { black_box(rust::scalar(MUL, black_box(&k), &k2)).ok(); })),
        ("scalar invert (mod n)", 5_000, Box::new(|| { black_box(blood::scalar(INV, black_box(&k), &k2)).ok(); }),
                                         Box::new(|| { black_box(rust::scalar(INV, black_box(&k), &k2)).ok(); })),
        ("decode compressed point", 5_000, Box::new(|| { black_box(blood::point(black_box(&peer_c), KEY)).ok(); }),
                                           Box::new(|| { black_box(rust::point(black_box(&peer_c), KEY)).ok(); })),
        ("decode uncompressed point", 50_000, Box::new(|| { black_box(blood::point(black_box(&peer), KEY)).ok(); }),
                                              Box::new(|| { black_box(rust::point(black_box(&peer), KEY)).ok(); })),
        ("k × G", 500, Box::new(|| { black_box(blood::mul_base(black_box(&k), COMPRESS)).ok(); }),
                       Box::new(|| { black_box(rust::mul_base(black_box(&k), COMPRESS)).ok(); })),
        ("k × P", 500, Box::new(|| { black_box(blood::mul(black_box(&k), &peer, COMPRESS)).ok(); }),
                       Box::new(|| { black_box(rust::mul(black_box(&k), &peer, COMPRESS)).ok(); })),
        ("ECDH", 500, Box::new(|| { black_box(blood::ecdh(black_box(&k), &peer)).ok(); }),
                      Box::new(|| { black_box(rust::ecdh(black_box(&k), &peer)).ok(); })),
        ("ECDSA sign (100 B, DER)", 500, Box::new(|| { black_box(blood::sign(MSG_DER, black_box(&k), &msg)).ok(); }),
                                         Box::new(|| { black_box(rust::sign(MSG_DER, black_box(&k), &msg)).ok(); })),
        ("ECDSA verify (100 B, DER)", 300, Box::new(|| { assert_eq!(blood::verify(MSG_DER, black_box(&key), &msg, &der), VALID); }),
                                           Box::new(|| { assert_eq!(rust::verify(MSG_DER, black_box(&key), &msg, &der), VALID); })),
        ("ECDSA verify (100 B, r ‖ s)", 300, Box::new(|| { assert_eq!(blood::verify(MSG_FIXED, black_box(&key), &msg, &sig), VALID); }),
                                             Box::new(|| { assert_eq!(rust::verify(MSG_FIXED, black_box(&key), &msg, &sig), VALID); })),
        ("hash to curve (100 B)", 2_000, Box::new(|| { black_box(blood::hash_to_curve(dst, black_box(&msg), COMPRESS)).ok(); }),
                                         Box::new(|| { black_box(rust::hash_to_curve(dst, black_box(&msg), COMPRESS)).ok(); })),
    ];
    println!("median of {runs} runs, per call");
    println!("| Operation | Blood | Rust | Blood time / Rust time |");
    println!("|---|---|---|---|");
    for (name, iters, b, r) in &ops {
        b();
        r();
        let (mut tb, mut tr) = (vec![], vec![]);
        for _ in 0..runs {
            tb.push(time(*iters, b));
            tr.push(time(*iters, r));
        }
        let (mb, mr) = (median(tb), median(tr));
        println!("| {name} | {} | {} | {:.2} |", show(mb), show(mr), mb / mr);
    }

    // Timing spread of the Blood side over classes of the SECRET input.
    println!();
    println!("timing spread, Blood: {} batches of 15 calls per class, classes in turn", runs * 20);
    println!("| Operation | secret | median | against random | fastest batch | against random |");
    println!("|---|---|---|---|---|---|");
    let n = rust::order();
    let mut one = [0u8; 32];
    one[31] = 1;
    let mut low = [0u8; 32];
    low[24..].copy_from_slice(&rng.u64().to_be_bytes());
    let mut sparse = [0u8; 32];
    sparse[0] = 0x40;
    let mut ones = [0xffu8; 32];
    ones[0] = 0x7f;
    let classes: [(&str, [u8; 32]); 6] = [
        ("random", k), ("1", one), ("n - 1", be_add(&n, -1)), ("64 low bits only", low), ("one bit set (2^254)", sparse),
        ("2^255 - 1 (all bits)", ones),
    ];
    let spread = |name: &str, f: &dyn Fn(&[u8; 32])| {
        // Short batches, the classes in turn, many rounds: what else the
        // machine is doing falls on every class alike.
        let mut t: Vec<Vec<f64>> = vec![vec![]; classes.len()];
        for (_, s) in &classes {
            f(s);
        }
        for _ in 0..runs * 20 {
            for (c, (_, s)) in classes.iter().enumerate() {
                t[c].push(time(15, || f(black_box(s))));
            }
        }
        let least = |v: &Vec<f64>| v.iter().cloned().fold(f64::MAX, f64::min);
        let (base, base_min) = (median(t[0].clone()), least(&t[0]));
        for (c, (label, _)) in classes.iter().enumerate() {
            let (m, lo) = (median(t[c].clone()), least(&t[c]));
            println!("| {name} | {label} | {} | {:+.2}% | {} | {:+.2}% |", show(m), (m / base - 1.0) * 100.0,
                     show(lo), (lo / base_min - 1.0) * 100.0);
        }
    };
    spread("ECDH, secret key", &|s| { black_box(blood::ecdh(s, &peer)).ok(); });
    spread("k × G, k", &|s| { black_box(blood::mul_base(s, COMPRESS)).ok(); });
    spread("sign, secret key", &|s| { black_box(blood::sign(MSG_FIXED, s, &msg)).ok(); });
    spread("hash to curve, message", &|s| { black_box(blood::hash_to_curve(dst, s, COMPRESS)).ok(); });
    spread("scalar invert, value", &|s| { black_box(blood::scalar(INV, s, &[])).ok(); });
}
