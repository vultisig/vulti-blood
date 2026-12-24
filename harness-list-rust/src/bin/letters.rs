//! `letters`: every character of Unicode as a title's first: where both apps
//! give one section and the core another, and how often each app is changed.
use std::collections::BTreeMap;
use std::rc::Rc;
use vb_list_model::model::*;
use vb_list_model::refs::Ref;
use vb_list_rust::{answer, index, refs};

fn main() {
    refs();
    let none = Rc::new(vec![]);
    let all: Vec<char> = (0..0x110000).filter_map(char::from_u32).collect();
    let cases: Vec<Case> = all.iter().map(|c| Case { vault_no: 0, vault: none.clone(), ask: Ask::Text { title: format!("{c}m"), file: String::new(), size: 0, point: ".".into() } }).collect();
    let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
    let ix = index(&none);
    let mut count: BTreeMap<&str, usize> = BTreeMap::new();
    let mut lines: BTreeMap<String, Vec<String>> = BTreeMap::new();
    for (i, x) in cases.iter().enumerate() {
        let l = |a: Answer| match a {
            Answer::Text { letter, .. } => letter as char,
            _ => unreachable!(),
        };
        let p = |b: &[u8]| l(Answer::parse(x.ask.op(), b).unwrap());
        let (k, s, r) = (p(&k[i]), p(&s[i]), l(answer(&ix, &x.ask)));
        let n = if k == s && s == r { "all alike" } else if k == s { "apps agree, core differs" } else if k == r { "as Kotlin, Swift changes" } else if s == r { "as Swift, Kotlin changes" } else { "as neither" };
        *count.entry(n).or_default() += 1;
        if n != "all alike" {
            lines.entry(format!("{n}: Kotlin {k} Swift {s} core {r}")).or_default().push(format!("{:04X}", all[i] as u32));
        }
    }
    println!("{count:?}");
    // Letters whose small letter came with a newer Unicode than a system's.
    let key = |b: &[u8]| match Answer::parse(cases[0].ask.op(), b).unwrap() {
        Answer::Text { key, .. } => key,
        _ => unreachable!(),
    };
    let mut new = [vec![], vec![]];
    for (i, x) in cases.iter().enumerate() {
        let Answer::Text { key: r, .. } = answer(&ix, &x.ask) else { unreachable!() };
        for (n, b) in [&k[i], &s[i]].into_iter().enumerate() {
            if key(b) != r {
                new[n].push(format!("{:04X}", all[i] as u32));
            }
        }
    }
    println!("lower case differs from Kotlin's {}: {}", new[0].len(), new[0].join(" "));
    println!("lower case differs from Swift's {}: {}", new[1].len(), new[1].join(" "));
    for (l, c) in lines {
        println!("{l}: {} {}", c.len(), c[..c.len().min(24)].join(" "));
    }
}
