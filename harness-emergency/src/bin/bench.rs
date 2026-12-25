//! Speed of the two sides on the same work, one thread, median of 15 runs.
//! Key shares cross as JSON on both sides, so both columns read and write it.

use std::hint::black_box;
use std::time::Instant;
use vem_emergency::gen::*;
use vem_emergency::*;

fn time(per: u32, mut f: impl FnMut()) -> f64 {
    let mut all: Vec<f64> = (0..16)
        .map(|_| {
            let t = Instant::now();
            (0..per).for_each(|_| f());
            t.elapsed().as_secs_f64() * 1e6 / per as f64
        })
        .skip(1)
        .collect();
    all.sort_by(f64::total_cmp);
    all[7]
}

fn line(what: &str, per: u32, op: i64, x: Args) {
    assert!(blood::call(op, x).0.is_ok() && rust::call(op, x).0.is_ok());
    let b = time(per, || drop(black_box(blood::call(op, x))));
    let r = time(per, || drop(black_box(rust::call(op, x))));
    println!("{what:<44} blood {b:>10.1} us   rust {r:>10.1} us   blood/rust {:.2}", b / r);
}

fn main() {
    let r = &mut Rng::for_case(1, 1);
    let f = loop {
        let f = Family::new(r);
        if f.member(1).json["public"]["verification_shares"].get("5").is_some() && f.member(1).root.is_some() {
            break f;
        }
    };
    let (k, pass, random) = (r.bytes(16), b"correct horse battery staple", r.bytes(172));
    let bodies = [4, 5].map(|i| f.member(i).body(f.epoch));
    let sealed = [0, 1].map(|i| craft::sealed(&k, 4, 4 + i as u8, &bodies[i], &r.array()));
    let text = |log2| format!("VULTIK1:{}", hex::encode_upper(craft::text(5, log2, &bodies[0], "correct horse battery staple", &[7; 28])));
    let (quick, full) = (text(10), text(20));
    let (own, four) = (f.member(1).text(), f.member(4).text());
    let x = Args::default();
    line("seal_emergency_key (2^20 rounds)", 1, SEAL_KEY, Args { a: &four, b: pass, random: &random, ..x });
    line("open_emergency_key (2^20), share_for", 1, OPEN, Args { a: full.as_bytes(), b: pass, c: &own, ..x });
    line("open_emergency_key (2^10), share_for", 20, OPEN, Args { a: quick.as_bytes(), b: pass, c: &own, ..x });
    line("is_emergency_key", 2000, IS_KEY, Args { a: quick.as_bytes(), ..x });
    line("HiddenKey seal", 200, HIDDEN_SEAL, Args { a: &k, b: &four, random: &random, ..x });
    line("HiddenKey open, share_for", 20, HIDDEN_OPEN, Args { a: &k, b: &sealed[1], c: &own, ..x });
    line("HiddenKey open twice, restore_pair", 10, RESTORE_PAIR, Args { a: &k, b: &sealed[1], c: &sealed[0], d: &f.group, ..x });
}
