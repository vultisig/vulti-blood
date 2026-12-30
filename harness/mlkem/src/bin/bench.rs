//! Speed of keygen / encaps / decaps: Blood against libcrux (as Vulti calls
//! it, its NEON code, its portable code). Median of RUNS runs of BATCH
//! operations each, the implementations interleaved run by run.
//!
//! `bench timing` instead runs a crude fixed-against-random timing test
//! (Welch's t, as dudect does) on the secret-dependent paths.

use std::hint::black_box;
use std::time::Instant;
use vb_mlkem::reference::Flavor;
use vb_mlkem::{blood, reference, Rng, CT_LEN, DK_LEN, EK_LEN};

const RUNS: usize = 15;
const BATCH: usize = 2000;

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

/// ns per call of each closure: median over RUNS, with min and max.
fn race(name: &str, fs: &mut [(&str, &mut dyn FnMut(usize))]) {
    let mut times: Vec<Vec<f64>> = vec![Vec::new(); fs.len()];
    for run in 0..RUNS + 1 {
        for (k, (_, f)) in fs.iter_mut().enumerate() {
            let t = Instant::now();
            for i in 0..BATCH {
                f(i);
            }
            let ns = t.elapsed().as_nanos() as f64 / BATCH as f64;
            // The first run warms up.
            if run > 0 {
                times[k].push(ns);
            }
        }
    }
    let base = median(times[0].clone());
    for (k, (label, _)) in fs.iter().enumerate() {
        let lo = times[k].iter().cloned().fold(f64::MAX, f64::min);
        let hi = times[k].iter().cloned().fold(0.0, f64::max);
        let med = median(times[k].clone());
        println!("{name:8} {label:22} median {:8.2} us  (min {:.2}, max {:.2})  x{:.2} of Blood", med / 1000.0, lo / 1000.0, hi / 1000.0, med / base);
    }
}

fn speed() {
    let mut rng = Rng::new(42);
    let seeds: Vec<[u8; 64]> = (0..BATCH).map(|_| rng.bytes()).collect();
    let ms: Vec<[u8; 32]> = (0..BATCH).map(|_| rng.bytes()).collect();
    let keys: Vec<([u8; EK_LEN], [u8; DK_LEN])> = seeds.iter().map(|s| reference::keygen(Flavor::Multiplexed, s)).collect();
    let cts: Vec<[u8; CT_LEN]> = keys.iter().zip(&ms).map(|(k, m)| reference::encaps(Flavor::Multiplexed, &k.0, m).0).collect();

    race("keygen", &mut [
        ("Blood", &mut |i| { black_box(blood::keygen(black_box(&seeds[i]))); }),
        ("libcrux (as Vulti)", &mut |i| { black_box(reference::keygen(Flavor::Multiplexed, black_box(&seeds[i]))); }),
        #[cfg(target_arch = "aarch64")]
        ("libcrux neon", &mut |i| { black_box(reference::keygen(Flavor::Neon, black_box(&seeds[i]))); }),
        ("libcrux portable", &mut |i| { black_box(reference::keygen(Flavor::Portable, black_box(&seeds[i]))); }),
    ]);
    race("encaps", &mut [
        ("Blood", &mut |i| { black_box(blood::encaps(black_box(&keys[i].0), &ms[i]).unwrap()); }),
        ("libcrux (as Vulti)", &mut |i| { black_box(reference::encaps(Flavor::Multiplexed, black_box(&keys[i].0), &ms[i])); }),
        #[cfg(target_arch = "aarch64")]
        ("libcrux neon", &mut |i| { black_box(reference::encaps(Flavor::Neon, black_box(&keys[i].0), &ms[i])); }),
        ("libcrux portable", &mut |i| { black_box(reference::encaps(Flavor::Portable, black_box(&keys[i].0), &ms[i])); }),
    ]);
    // Blood's encaps includes the key check; libcrux's does not. The check alone:
    race("check_ek", &mut [
        ("Blood", &mut |i| { black_box(blood::check_ek(black_box(&keys[i].0))); }),
        ("libcrux (as Vulti)", &mut |i| { black_box(reference::check_ek(Flavor::Multiplexed, black_box(&keys[i].0))); }),
        ("libcrux portable", &mut |i| { black_box(reference::check_ek(Flavor::Portable, black_box(&keys[i].0))); }),
    ]);
    race("decaps", &mut [
        ("Blood (unchecked)", &mut |i| { black_box(blood::decaps_internal(black_box(&keys[i].1), &cts[i])); }),
        ("Blood (hash check)", &mut |i| { black_box(blood::decaps(black_box(&keys[i].1), &cts[i]).unwrap()); }),
        ("libcrux (as Vulti)", &mut |i| { black_box(reference::decaps(Flavor::Multiplexed, black_box(&keys[i].1), &cts[i])); }),
        #[cfg(target_arch = "aarch64")]
        ("libcrux neon", &mut |i| { black_box(reference::decaps(Flavor::Neon, black_box(&keys[i].1), &cts[i])); }),
        ("libcrux portable", &mut |i| { black_box(reference::decaps(Flavor::Portable, black_box(&keys[i].1), &cts[i])); }),
    ]);
    // What Vulti does on open: the key pair again from the seed, then decaps.
    race("open", &mut [
        ("Blood", &mut |i| { let k = blood::keygen(black_box(&seeds[i])); black_box(blood::decaps(&k.1, &cts[i]).unwrap()); }),
        ("libcrux (as Vulti)", &mut |i| { let k = reference::keygen(Flavor::Multiplexed, black_box(&seeds[i])); black_box(reference::decaps(Flavor::Multiplexed, &k.1, &cts[i])); }),
        ("libcrux portable", &mut |i| { let k = reference::keygen(Flavor::Portable, black_box(&seeds[i])); black_box(reference::decaps(Flavor::Portable, &k.1, &cts[i])); }),
    ]);
}

/// Welch's t between two classes of timings, after dropping each class's
/// slowest 10% (interrupts, core migrations). |t| above about 4.5 is the
/// customary sign of a timing difference; below it nothing was detected,
/// which is not a proof.
fn welch(mut a: Vec<f64>, mut b: Vec<f64>) -> (f64, f64, f64) {
    for v in [&mut a, &mut b] {
        v.sort_by(|x, y| x.partial_cmp(y).unwrap());
        v.truncate(v.len() * 9 / 10);
    }
    let stat = |v: &Vec<f64>| {
        let n = v.len() as f64;
        let mean = v.iter().sum::<f64>() / n;
        let var = v.iter().map(|x| (x - mean) * (x - mean)).sum::<f64>() / (n - 1.0);
        (mean, var, n)
    };
    let (ma, va, na) = stat(&a);
    let (mb, vb, nb) = stat(&b);
    ((ma - mb) / (va / na + vb / nb).sqrt(), ma, mb)
}

/// Times `f(class)` with the class drawn at random per sample.
fn fixed_vs_random(name: &str, samples: usize, rng: &mut Rng, f: &mut dyn FnMut(bool, usize)) {
    let mut a = Vec::with_capacity(samples);
    let mut b = Vec::with_capacity(samples);
    for i in 0..samples + 2000 {
        let class = rng.next() & 1 == 0;
        let t = Instant::now();
        f(class, i);
        let ns = t.elapsed().as_nanos() as f64;
        if i >= 2000 {
            if class { a.push(ns) } else { b.push(ns) }
        }
    }
    let (t, ma, mb) = welch(a, b);
    println!("{name:60} t = {t:7.2}   means {ma:9.1} ns / {mb:9.1} ns");
}

fn timing() {
    let samples: usize = std::env::var("MLKEM_T").ok().and_then(|s| s.parse().ok()).unwrap_or(200_000);
    let rounds: usize = std::env::var("MLKEM_ROUNDS").ok().and_then(|s| s.parse().ok()).unwrap_or(5);
    let mut rng = Rng::new(7);
    let seed: [u8; 64] = rng.bytes();
    let (ek, dk) = reference::keygen(Flavor::Multiplexed, &seed);
    // Every class is a pool of the same size on the heap, walked in the same
    // order, so the two classes differ in their contents only (a "fixed"
    // class is a pool of copies).
    let pool = 512;
    let valid: Vec<[u8; CT_LEN]> = (0..pool).map(|_| reference::encaps(Flavor::Multiplexed, &ek, &rng.bytes()).0).collect();
    let valid2: Vec<[u8; CT_LEN]> = (0..pool).map(|_| reference::encaps(Flavor::Multiplexed, &ek, &rng.bytes()).0).collect();
    let damaged: Vec<[u8; CT_LEN]> = valid.iter().map(|c| { let mut c = *c; c[rng.below(CT_LEN)] ^= 1 << rng.below(8); c }).collect();
    let random: Vec<[u8; CT_LEN]> = (0..pool).map(|_| rng.bytes()).collect();
    let one_ct: Vec<[u8; CT_LEN]> = vec![valid2[0]; pool];
    let seeds: Vec<[u8; 64]> = (0..pool).map(|_| rng.bytes()).collect();
    let one_seed: Vec<[u8; 64]> = vec![rng.bytes(); pool];
    let ms: Vec<[u8; 32]> = (0..pool).map(|_| rng.bytes()).collect();
    let zero_ms: Vec<[u8; 32]> = vec![[0u8; 32]; pool];
    let ones_ms: Vec<[u8; 32]> = vec![[0xffu8; 32]; pool];
    println!("samples per test: {samples}; |t| > 4.5 would indicate a timing difference");
    for round in 0..rounds {
        println!("-- round {round}");
        fixed_vs_random("Blood   decaps: valid ciphertext / one bit damaged", samples, &mut rng, &mut |c, i| {
            black_box(blood::decaps_internal(&dk, if c { &valid[i % pool] } else { &damaged[i % pool] }));
        });
        fixed_vs_random("libcrux decaps: valid ciphertext / one bit damaged", samples, &mut rng, &mut |c, i| {
            black_box(reference::decaps(Flavor::Multiplexed, &dk, if c { &valid[i % pool] } else { &damaged[i % pool] }));
        });
        fixed_vs_random("Blood   decaps: valid ciphertext / random bytes", samples, &mut rng, &mut |c, i| {
            black_box(blood::decaps_internal(&dk, if c { &valid[i % pool] } else { &random[i % pool] }));
        });
        fixed_vs_random("libcrux decaps: valid ciphertext / random bytes", samples, &mut rng, &mut |c, i| {
            black_box(reference::decaps(Flavor::Multiplexed, &dk, if c { &valid[i % pool] } else { &random[i % pool] }));
        });
        fixed_vs_random("Blood   decaps: one valid ciphertext / varying valid", samples, &mut rng, &mut |c, i| {
            black_box(blood::decaps_internal(&dk, if c { &one_ct[i % pool] } else { &valid[i % pool] }));
        });
        fixed_vs_random("libcrux decaps: one valid ciphertext / varying valid", samples, &mut rng, &mut |c, i| {
            black_box(reference::decaps(Flavor::Multiplexed, &dk, if c { &one_ct[i % pool] } else { &valid[i % pool] }));
        });
        fixed_vs_random("Blood   encaps: m all zero / random m", samples, &mut rng, &mut |c, i| {
            black_box(blood::encaps(&ek, if c { &zero_ms[i % pool] } else { &ms[i % pool] }).unwrap());
        });
        fixed_vs_random("libcrux encaps: m all zero / random m", samples, &mut rng, &mut |c, i| {
            black_box(reference::encaps(Flavor::Multiplexed, &ek, if c { &zero_ms[i % pool] } else { &ms[i % pool] }));
        });
        fixed_vs_random("Blood   encaps: m all zero / m all ones", samples, &mut rng, &mut |c, i| {
            black_box(blood::encaps(&ek, if c { &zero_ms[i % pool] } else { &ones_ms[i % pool] }).unwrap());
        });
        fixed_vs_random("libcrux encaps: m all zero / m all ones", samples, &mut rng, &mut |c, i| {
            black_box(reference::encaps(Flavor::Multiplexed, &ek, if c { &zero_ms[i % pool] } else { &ones_ms[i % pool] }));
        });
        // Expected to differ in both: the matrix is rejection-sampled from
        // rho, which is public and changes with the seed.
        fixed_vs_random("Blood   keygen: one seed / varying seeds (public rho)", samples / 2, &mut rng, &mut |c, i| {
            black_box(blood::keygen(if c { &one_seed[i % pool] } else { &seeds[i % pool] }));
        });
        fixed_vs_random("libcrux keygen: one seed / varying seeds (public rho)", samples / 2, &mut rng, &mut |c, i| {
            black_box(reference::keygen(Flavor::Multiplexed, if c { &one_seed[i % pool] } else { &seeds[i % pool] }));
        });
        // Controls that must show nothing: the same contents in both classes.
        fixed_vs_random("control: Blood   decaps, two pools of valid ciphertexts", samples, &mut rng, &mut |c, i| {
            black_box(blood::decaps_internal(&dk, if c { &valid[i % pool] } else { &valid2[i % pool] }));
        });
        fixed_vs_random("control: libcrux decaps, two pools of valid ciphertexts", samples, &mut rng, &mut |c, i| {
            black_box(reference::decaps(Flavor::Multiplexed, &dk, if c { &valid[i % pool] } else { &valid2[i % pool] }));
        });
    }
}

fn main() {
    assert_eq!(blood::sizes()[0], 3);
    if std::env::args().nth(1).as_deref() == Some("timing") {
        timing()
    } else {
        speed()
    }
}
