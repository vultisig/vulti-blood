//! Speed of every public operation, one thread. Inputs are read once and the
//! operation repeated inside each library, so key shares' JSON (blood/shares)
//! is not in it. Blood and Rust runs alternate, 31 of each: the
//! median time of each, and the median of the 31 ratios.
//!   bench                         all
//!   bench <text>                  those whose name has it
//!   bench <blood|rust> <operation number> <times>     one, for a profiler

use std::time::Instant;
use vem_emergency::gen::*;
use vem_emergency::*;

struct Inputs {
    k: Vec<u8>,
    sealed: [Vec<u8>; 2],
    quick: String,
    full: String,
    code: String,
    own: Vec<u8>,
    four: Vec<u8>,
    group: Vec<u8>,
}

const PASS: &str = "correct horse battery staple";

fn inputs() -> Inputs {
    let r = &mut Rng::for_case(1, 1);
    let f = loop {
        let f = Family::new(r);
        if f.member(1).json["public"]["verification_shares"].get("5").is_some() && f.member(1).root.is_some() {
            break f;
        }
    };
    let k = r.bytes(16);
    let bodies = [4, 5].map(|i| f.member(i).body(f.epoch));
    let sealed = [0, 1].map(|i| craft::sealed(&k, 4, 4 + i as u8, &bodies[i], &r.array()));
    let text = |v, log2, b: &[u8]| format!("VULTIK1:{}", hex::encode_upper(craft::text(v, log2, b, PASS, &[7; 28])));
    let (quick, full) = (text(5, 10, &bodies[0]), text(5, 20, &bodies[0]));
    let code = text(6, 10, &[&bodies[0][..], &sealed[1]].concat());
    Inputs { quick, full, code, own: f.member(1).text(), four: f.member(4).text(), group: f.group.clone(), k, sealed }
}

fn main() {
    let i = inputs();
    let (x, p) = (Args { n: 7, ..Args::default() }, PASS.as_bytes());
    let all: [(&str, i64, u64, Args); 16] = [
        ("`seal_emergency_key`", SEAL_KEY, 1, Args { a: &i.four, b: p, ..x }),
        ("`decoy_emergency_key`", DECOY_KEY, 1, Args { b: p, ..x }),
        ("`seal_emergency_code`", SEAL_CODE, 1, Args { a: &i.four, b: p, c: &i.sealed[1], ..x }),
        ("`decoy_emergency_code`", DECOY_CODE, 1, Args { b: p, ..x }),
        ("`open_emergency_key`, 2^20 rounds", OPEN, 1, Args { a: i.full.as_bytes(), b: p, ..x }),
        ("`open_emergency_key`, 2^10 rounds", OPEN, 100, Args { a: i.quick.as_bytes(), b: p, ..x }),
        ("`is_emergency_key`", IS_KEY, 20_000, Args { a: i.quick.as_bytes(), ..x }),
        ("`OpenedKey::share_for`", HIDDEN_SHARE_FOR, 20, Args { a: &i.k, b: &i.own, c: &i.sealed[1], ..x }),
        ("`restore_pair`", RESTORE_PAIR, 5, Args { a: &i.k, b: &i.sealed[1], c: &i.sealed[0], d: &i.group, ..x }),
        ("`HiddenKey::random`, `to_bytes`", HIDDEN_RANDOM, 10_000, x),
        ("`HiddenKey` equality", SAME, 2_000_000, Args { a: &i.k, b: &i.k, ..x }),
        ("`HiddenKey::seal`", HIDDEN_SEAL, 5_000, Args { a: &i.k, b: &i.four, ..x }),
        ("`HiddenKey::decoy_sealed`", DECOY_SEALED, 10_000, x),
        ("`HiddenKey::open`", HIDDEN_OPEN, 5_000, Args { a: &i.k, b: &i.sealed[1], ..x }),
        ("`HiddenKey::spare_from`", SPARE_FROM, 5_000, Args { a: &i.k, b: i.code.as_bytes(), d: p, ..x }),
        ("`export_members`", MEMBERS_OF, 100_000, Args { a: &[3, 1, 2], ..x }),
    ];
    let args: Vec<String> = std::env::args().skip(1).collect();
    if let [side, op, times] = &args[..] {
        let (op, times) = (op.parse().unwrap(), times.parse().unwrap());
        let x = all.iter().find(|a| a.1 == op).unwrap().3;
        let r = if side == "blood" { blood::again(op, times, x) } else { rust_again::again(op, times, x) };
        return println!("{r}");
    }
    println!("| Operation | Rust µs | Blood µs | Blood / Rust |\n|---|---|---|---|");
    for (what, op, times, x) in all {
        if args.first().is_some_and(|a| !what.contains(a.as_str())) {
            continue;
        }
        assert_eq!(blood::again(op, times.min(50), x), rust_again::again(op, times.min(50), x), "{what}");
        let mut t = [vec![], vec![]];
        for _ in 0..31 {
            for (side, t) in t.iter_mut().enumerate() {
                let s = Instant::now();
                std::hint::black_box(if side == 0 { blood::again(op, times, x) } else { rust_again::again(op, times, x) });
                t.push(s.elapsed().as_secs_f64() * 1e6 / times as f64);
            }
        }
        let mid = |mut t: Vec<f64>| {
            t.sort_by(f64::total_cmp);
            t[15]
        };
        let ratio = mid(t[0].iter().zip(&t[1]).map(|(b, r)| b / r).collect());
        let [b, r] = t.map(mid);
        println!("| {what} | {r:.3} | {b:.3} | {ratio:.3} |");
    }
}
