//! Which app the port answers as, where they agree and where they part:
//! `agree [cases] [seed]...`. With `--show N`, N cases of each class in which
//! both apps agree and the port does not.
use std::collections::BTreeMap;
use vb_list_model::compare;
use vb_list_model::model::*;
use vb_list_model::{gen, refs::Ref, rule};

fn main() {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    let show = args.iter().position(|a| a == "--show").map_or(0, |i| {
        args.remove(i);
        args.remove(i).parse::<usize>().unwrap()
    });
    let n = args.first().map_or(10_000, |a| a.parse::<usize>().unwrap());
    let seeds: Vec<u64> = args.iter().skip(1).map(|a| a.parse().unwrap()).collect();
    let mut by: BTreeMap<&str, (usize, Vec<String>)> = BTreeMap::new();
    for seed in seeds {
        let cases: Vec<Case> = gen::cases(seed, n / 10, 10, |r, _| 1 + r.below(60) as usize).into_iter().map(|c| c.1).collect();
        let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
        let mut c = [0; 6];
        for (i, x) in cases.iter().enumerate() {
            if matches!(&x.ask, Ask::View { factor, .. } if factor.0 != 0) {
                c[5] += 1;
                continue;
            }
            let p = |b: &[u8]| Answer::parse(x.ask.op(), b).unwrap();
            let (k, s, r) = (p(&k[i]), p(&s[i]), rule::answer(x));
            let (ks, kr, sr) = (compare::why(x, &k, &s), compare::why(x, &k, &r), compare::why(x, &s, &r));
            let class = match (ks.is_empty(), kr.is_empty(), sr.is_empty()) {
                (_, true, true) => 0,
                (true, ..) => 4,
                (_, true, _) => 1,
                (_, _, true) => 2,
                _ => 3,
            };
            c[class] += 1;
            if class == 4 {
                for w in kr {
                    let e = by.entry(w).or_default();
                    e.0 += 1;
                    if e.1.len() < show {
                        e.1.push(compare::detail(x, &k, &r));
                    }
                }
            }
        }
        println!("seed {seed}: all three {}, Kotlin only {}, Swift only {}, all differ {}, BOTH APPS AGREE AND THE RULE DIFFERS {}; {} left out", c[0], c[1], c[2], c[3], c[4], c[5]);
    }
    for (w, (n, d)) in by {
        println!("  {w}: {n}");
        d.iter().for_each(|d| println!("{d}"));
    }
}
