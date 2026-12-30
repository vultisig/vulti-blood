//! rules gen CASES EACH            EACH cases of every rule
//! rules diff CASES A B [SHOW]     where two runners' answers differ, by rule
//!                                 and by part of the answer, with SHOW examples

use std::collections::BTreeMap;
use std::fs::read_to_string;
use std::io::Write;
use vb_kit::Rng;
use vb_rules::RULES;

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a[0] == "gen" {
        let mut out = std::io::BufWriter::new(std::fs::File::create(&a[1]).unwrap());
        for (letter, _, case) in RULES {
            let mut r = Rng::new(letter as u64);
            for _ in 0..a[2].parse().unwrap() {
                writeln!(out, "{}", case(&mut r)).unwrap();
            }
        }
        return;
    }
    let [cases, x, y] = [&a[1], &a[2], &a[3]].map(|f| read_to_string(f).unwrap());
    let show: usize = a.get(4).map_or(0, |n| n.parse().unwrap());
    assert_eq!((cases.lines().count(), cases.lines().count()), (x.lines().count(), y.lines().count()));
    for (letter, name, _) in RULES {
        let (mut all, mut same) = (0, 0);
        let mut parts: BTreeMap<usize, Vec<String>> = BTreeMap::new();
        for ((c, p), q) in cases.lines().zip(x.lines()).zip(y.lines()) {
            if !c.starts_with(letter) {
                continue;
            }
            all += 1;
            // The check against a whole roster is Kotlin's alone.
            let own = |s: &str| match letter {
                'R' if p.ends_with('-') || q.ends_with('-') => s.rsplit_once(' ').unwrap().0.to_owned(),
                _ => s.to_owned(),
            };
            let (p, q) = (&own(p), &own(q));
            same += usize::from(p == q);
            for (i, (p, q)) in p.split(' ').zip(q.split(' ')).enumerate() {
                if p != q {
                    parts.entry(i).or_default().push(format!("{c}\n      {p}\n      {q}"));
                }
            }
        }
        println!("{name}: {all} cases, {} differ", all - same);
        for (i, of) in parts {
            println!("  part {i}: {}", of.len());
            for e in of.iter().take(show) {
                println!("    {e}");
            }
        }
    }
}
