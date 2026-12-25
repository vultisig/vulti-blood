//! Speed of blood/frost against the Rust crates, the same call shapes on
//! both sides (bytes in, bytes out), release build: the median of several
//! runs, nanoseconds a call. `bench timing` instead runs a crude check of
//! whether time depends on a secret scalar (see reports/crypto/frost.md).

use std::hint::black_box;
use std::time::Instant;
use vf_frost::*;

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

/// Nanoseconds a call: the median of `runs` runs of `iters` calls.
fn time(iters: u32, runs: u32, mut f: impl FnMut(u32)) -> f64 {
    for i in 0..iters / 4 + 1 {
        f(i);
    }
    median(
        (0..runs)
            .map(|_| {
                let t = Instant::now();
                for i in 0..iters {
                    f(i);
                }
                t.elapsed().as_nanos() as f64 / iters as f64
            })
            .collect(),
    )
}

fn row(name: &str, b: f64, r: f64) {
    println!("| {name} | {:.0} | {:.0} | {:.1}x |", b, r, b / r);
}

fn speed() {
    let mut rng = Rng(7);
    let zero = [0u8; 32];
    let scalars: Vec<[u8; 32]> = (0..64).map(|_| rust::sc(5, &rng.bytes::<32>(), &zero).1).collect();
    let points: Vec<[u8; 32]> = scalars.iter().map(|s| rust::pt(5, &zero, &zero, s).1).collect();
    let s = |i: u32| &scalars[i as usize % 64];
    let p = |i: u32| &points[i as usize % 64];
    let mut o = [0u8; 32];
    println!("| operation | Blood ns | Rust ns | Blood / Rust |");
    println!("|---|---|---|---|");
    row("scalar multiply mod l", time(20000, 9, |i| { blood::sc(2, s(i), s(i + 1), &mut o); }), time(20000, 9, |i| { black_box(rust::sc(2, s(i), s(i + 1))); }));
    row("scalar from 64 bytes", time(20000, 9, |i| { let mut w = [0u8; 64]; w[..32].copy_from_slice(s(i)); w[32..].copy_from_slice(s(i + 1)); blood::sc(6, &w, &zero, &mut o); }), time(20000, 9, |i| { let mut w = [0u8; 64]; w[..32].copy_from_slice(s(i)); w[32..].copy_from_slice(s(i + 1)); black_box(rust::sc(6, &w, &zero)); }));
    row("scalar invert", time(2000, 9, |i| { blood::sc(3, s(i), &zero, &mut o); }), time(2000, 9, |i| { black_box(rust::sc(3, s(i), &zero)); }));
    row("point decompress + compress + order checks", time(1000, 9, |i| { blood::pt(0, p(i), &zero, &zero, &mut o); }), time(1000, 9, |i| { black_box(rust::pt(0, p(i), &zero, &zero)); }));
    row("point add (decompress 2, add, compress)", time(2000, 9, |i| { blood::pt(1, p(i), p(i + 1), &zero, &mut o); }), time(2000, 9, |i| { black_box(rust::pt(1, p(i), p(i + 1), &zero)); }));
    row("s*P, constant time", time(1000, 9, |i| { blood::pt(4, p(i), &zero, s(i), &mut o); }), time(1000, 9, |i| { black_box(rust::pt(4, p(i), &zero, s(i))); }));
    row("s*B, constant time", time(1000, 9, |i| { blood::pt(5, &zero, &zero, s(i), &mut o); }), time(1000, 9, |i| { black_box(rust::pt(5, &zero, &zero, s(i))); }));
    row("a*P + b*B, variable time", time(1000, 9, |i| { blood::pt(6, p(i), s(i + 1), s(i), &mut o); }), time(1000, 9, |i| { black_box(rust::pt(6, p(i), s(i + 1), s(i))); }));

    let msg = [0x5au8; 100];
    let signed: Vec<([u8; 32], [u8; 64])> = (0..64).map(|_| rust::ed_sign(&rng.bytes(), &msg)).collect();
    row("Ed25519 verify, 100-byte message", time(1000, 9, |i| { let (k, g) = &signed[i as usize % 64]; black_box(blood::ed_verify(k, &msg, g)); }), time(1000, 9, |i| { let (k, g) = &signed[i as usize % 64]; black_box(rust::ed_verify(k, &msg, g)); }));

    let (key, members) = rust::deal(&[1, 2, 3], 2, &mut rng);
    let (a, b) = (&members[0], &members[2]);
    let vs: Vec<Entry> = members.iter().map(|m| (m.id, m.verifying_share)).collect();
    let (ra, rb): ([u8; 64], [u8; 64]) = (rng.bytes(), rng.bytes());
    let (na, ca) = rust::commit(&a.secret, &ra).unwrap();
    let (nb, cb) = rust::commit(&b.secret, &rb).unwrap();
    let signers = [(a.id, ca), (b.id, cb)];
    let za = rust::sign(&na, &ca, a, &key, 2, &signers, &msg).unwrap();
    let zb = rust::sign(&nb, &cb, b, &key, 2, &signers, &msg).unwrap();
    let shares = [(a.id, za), (b.id, zb)];
    row("FROST round one (commit)", time(500, 9, |_| { black_box(blood::commit(&a.secret, &ra).unwrap()); }), time(500, 9, |_| { black_box(rust::commit(&a.secret, &ra).unwrap()); }));
    row("FROST round two (one signature share)", time(300, 9, |_| { black_box(blood::sign(&na, &ca, a, &key, 2, &signers, &msg).unwrap()); }), time(300, 9, |_| { black_box(rust::sign(&na, &ca, a, &key, 2, &signers, &msg).unwrap()); }));
    row("FROST aggregate (and verify)", time(300, 9, |_| { black_box(blood::aggregate(&signers, &msg, &shares, &key, &vs, 2).unwrap()); }), time(300, 9, |_| { black_box(rust::aggregate(&signers, &msg, &shares, &key, &vs, 2).unwrap()); }));
    type Side = (
        fn(&[u8; 32], &[u8; 64]) -> Result<([u8; 64], [u8; 64]), i64>,
        fn(&[u8; 64], &[u8; 64], &Member, &[u8; 32], u16, &[Signer], &[u8]) -> Result<[u8; 32], i64>,
        fn(&[Signer], &[u8], &[Entry], &[u8; 32], &[Entry], u16) -> Result<[u8; 64], i64>,
    );
    let whole = |side: Side| {
        let (commit, sign, aggregate) = side;
        let (na, ca) = commit(&a.secret, &ra).unwrap();
        let (nb, cb) = commit(&b.secret, &rb).unwrap();
        let signers = [(a.id, ca), (b.id, cb)];
        let za = sign(&na, &ca, a, &key, 2, &signers, &msg).unwrap();
        let zb = sign(&nb, &cb, b, &key, 2, &signers, &msg).unwrap();
        aggregate(&signers, &msg, &[(a.id, za), (b.id, zb)], &key, &vs, 2).unwrap()
    };
    row("FROST whole two-signer signature", time(100, 9, |_| { black_box(whole((blood::commit, blood::sign, blood::aggregate))); }), time(100, 9, |_| { black_box(whole((rust::commit, rust::sign, rust::aggregate))); }));
}

/// Welch's t between two sets of timings.
fn welch(a: &[f64], b: &[f64]) -> f64 {
    let m = |v: &[f64]| v.iter().sum::<f64>() / v.len() as f64;
    let var = |v: &[f64], m: f64| v.iter().map(|x| (x - m) * (x - m)).sum::<f64>() / (v.len() - 1) as f64;
    let (ma, mb) = (m(a), m(b));
    (ma - mb) / (var(a, ma) / a.len() as f64 + var(b, mb) / b.len() as f64).sqrt()
}

/// Drops the slowest tenth (interrupts) of a class.
fn trimmed(mut v: Vec<f64>) -> Vec<f64> {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v.truncate(v.len() * 9 / 10);
    v
}

/// Times `f` on a fixed class of secret against random secrets, the two
/// interleaved at random, and prints Welch's t: under about 4.5 there is no
/// evidence here that time depends on the class (which is not proof).
fn leak(name: &str, n: usize, fixed: &[u8; 32], rng: &mut Rng, mut f: impl FnMut(&[u8; 32])) {
    let zero = [0u8; 32];
    // Every input is made before any is timed, so that making a random one
    // does not disturb the caches before only that class's calls.
    let inputs: Vec<(usize, [u8; 32])> = (0..2 * n)
        .map(|_| {
            let class = rng.below(2) as usize;
            let random = rust::sc(5, &rng.bytes::<32>(), &zero).1;
            (class, if class == 0 { *fixed } else { random })
        })
        .collect();
    let mut t = [Vec::with_capacity(n), Vec::with_capacity(n)];
    for (class, s) in &inputs {
        let start = Instant::now();
        f(s);
        t[*class].push(start.elapsed().as_nanos() as f64);
    }
    let [a, b] = t;
    let (a, b) = (trimmed(a), trimmed(b));
    let mean = |v: &[f64]| v.iter().sum::<f64>() / v.len() as f64;
    println!("| {name} | {} + {} | {:.0} | {:.0} | {:+.2} |", a.len(), b.len(), mean(&a), mean(&b), welch(&a, &b));
}

fn timing() {
    let mut rng = Rng(11);
    let zero = [0u8; 32];
    let mut one = [0u8; 32];
    one[0] = 1;
    // l - 1: every window but the top at its largest values.
    let top = rust::sc(4, &one, &zero).1;
    let low = {
        let mut b = [0u8; 32];
        b[0] = 0x10;
        b
    };
    let point = rust::pt(5, &zero, &zero, &rng.bytes()).1;
    let random: [u8; 64] = rng.bytes();
    let mut o = [0u8; 32];
    println!("| secret-dependent call | samples kept | fixed ns | random ns | Welch t |");
    println!("|---|---|---|---|---|");
    for (label, fixed) in [("zero", &zero), ("one", &one), ("16", &low), ("l - 1", &top)] {
        leak(&format!("s*B, s = {label} against random s"), 20000, fixed, &mut rng, |s| { blood::pt(5, &zero, &zero, s, &mut o); });
    }
    for (label, fixed) in [("zero", &zero), ("l - 1", &top)] {
        leak(&format!("s*P, s = {label} against random s"), 20000, fixed, &mut rng, |s| { blood::pt(4, &point, &zero, s, &mut o); });
        leak(&format!("scalar multiply, one factor {label} against random"), 200000, fixed, &mut rng, |s| { blood::sc(2, s, &point, &mut o); });
        leak(&format!("commit, signing share {label} against random"), 10000, fixed, &mut rng, |s| { black_box(blood::commit(s, &random).unwrap()); });
    }
    // The control: the variable-time multiplication must show a difference.
    leak("CONTROL s*P variable time, s = one against random s", 5000, &one, &mut rng, |s| { blood::pt(7, &point, &zero, s, &mut o); });
}

fn main() {
    if std::env::args().nth(1).as_deref() == Some("timing") {
        timing()
    } else {
        speed()
    }
}
