//! Counts how the two apps differ from each other and from the rule, on
//! fresh cases: `differences [vaults] [seed]`, ten asks a vault. With
//! `--sweep`, every Unicode character through the letter, lowercase and trim.
use std::rc::Rc;
use vb_list_model::compare::{self, Counts};
use vb_list_model::model::*;
use vb_list_model::{gen, refs::Ref, rule, Blood};

fn sweep() {
    let all: Vec<char> = (0..=0x10FFFFu32).filter_map(char::from_u32).collect();
    let none = Rc::new(vec![]);
    let cases: Vec<Case> = all
        .iter()
        .map(|c| Case { vault_no: 0, vault: none.clone(), ask: Ask::Text { title: c.to_string(), file: format!("a.{c}"), size: 1, point: ".".into() } })
        .collect();
    let blood = Blood::load();
    let parse = |b: &[u8]| Answer::parse(4, b).unwrap();
    let k: Vec<Answer> = Ref::Kotlin.run(&cases).iter().map(|b| parse(b)).collect();
    let s: Vec<Answer> = Ref::Swift.run(&cases).iter().map(|b| parse(b)).collect();
    let r: Vec<Answer> = cases.iter().map(rule::answer).collect();
    let mut sides = vec![("Kotlin", "Swift", &k, &s), ("Kotlin", "rule", &k, &r), ("Swift", "rule", &s, &r)];
    let b: Vec<Answer>;
    if let Some(l) = &blood {
        b = cases.iter().map(|c| parse(l.run(c).bytes().expect("an answer"))).collect();
        assert_eq!(l.lib.traps(), 0);
        sides.push(("Blood", "rule", &b, &r));
    }
    println!("sweep of {} characters", all.len());
    for i in 0..all.len() {
        let not = compare::overruled(&k[i], &s[i], sides.last().unwrap().2.get(i).unwrap());
        if !not.is_empty() {
            println!("  THE APPS AGREE AND {} DIFFERS: U+{:04X} {not:?}", sides.last().unwrap().0, all[i] as u32);
        }
    }
    for (x, y, p, q) in sides {
        for (n, what) in ["letter", "lowercase", "trim", "capital"].iter().enumerate() {
            let part = |a: &Answer| match a {
                Answer::Text { letter, key, trimmed, kind, .. } => [(*letter as char).to_string(), key.clone(), trimmed.clone(), kind.clone()][n].clone(),
                _ => unreachable!(),
            };
            let d: Vec<usize> = (0..all.len()).filter(|i| part(&p[*i]) != part(&q[*i])).collect();
            let show: Vec<String> = d.iter().take(24).map(|i| format!("U+{:04X} {:?}/{:?}", all[*i] as u32, part(&p[*i]), part(&q[*i]))).collect();
            println!("  {x} / {y}, {what}: {} differ {}", d.len(), show.join(", "));
        }
    }
}

/// The same cases in another language against English: what depends on the device.
fn locales() {
    let cases: Vec<Case> = gen::cases(0x10CA1E, 400, 10, |r, _| 1 + r.below(60) as usize).into_iter().map(|c| c.1).collect();
    for (r, places) in [(Ref::Swift, ["sv_SE", "tr_TR", "de_DE"]), (Ref::Kotlin, ["sv_SE", "tr_TR", "de_DE"])] {
        let en = r.run(&cases);
        for l in places {
            let other = r.run_in(&cases, l);
            let mut t = Counts::default();
            for (i, c) in cases.iter().enumerate() {
                let p = |b: &[u8]| Answer::parse(c.ask.op(), b).unwrap();
                t.add("all", c, &p(&en[i]), &p(&other[i]));
            }
            println!("{}", t.report(&format!("{r:?} en_US / {l}")));
        }
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.first().is_some_and(|a| a == "--sweep") {
        return sweep();
    }
    if args.first().is_some_and(|a| a == "--locales") {
        return locales();
    }
    let n = |i: usize, d: u64| args.get(i).map_or(d, |a| a.parse().unwrap());
    let cases = gen::cases(n(1, 0xD1FF), n(0, 1200) as usize, 10, |r, _| 1 + r.below(60) as usize);
    let only: Vec<Case> = cases.iter().map(|c| c.1.clone()).collect();
    let (k, s) = (Ref::Kotlin.run(&only), Ref::Swift.run(&only));
    let mut t = [Counts::default(), Counts::default(), Counts::default()];
    let show: Option<String> = std::env::var("VB_SHOW").ok();
    let mut skipped = 0;
    for (i, (script, c)) in cases.iter().enumerate() {
        let p = |b: &[u8]| Answer::parse(c.ask.op(), b).expect("a runner's answer");
        let (k, s, r) = (p(&k[i]), p(&s[i]), rule::answer(c));
        let tag = format!("{script:?}");
        if let Some(w) = &show {
            for (n, a, b) in [("K/S", &k, &s), ("K/r", &k, &r), ("S/r", &s, &r)] {
                if compare::why(c, a, b).iter().any(|x| w == &format!("{n} {x}")) {
                    println!("{}", compare::detail(c, a, b));
                }
            }
        }
        // 2FA by kind is on the Mac and iPhone only: Kotlin cannot be asked.
        if matches!(&c.ask, Ask::View { factor, .. } if factor.0 != 0) {
            skipped += 1;
        } else {
            t[0].add(&tag, c, &k, &s);
            t[1].add(&tag, c, &k, &r);
        }
        t[2].add(&tag, c, &s, &r);
    }
    println!("{skipped} cases name one way of 2FA, which Kotlin does not have: not in its rows\n");
    for (c, name) in t.iter().zip(["Kotlin / Swift", "Kotlin / rule", "Swift / rule"]) {
        println!("{}", c.report(name));
    }
    if args.iter().any(|a| a == "--first") {
        for (c, name) in t.iter().zip(["Kotlin / Swift", "Kotlin / rule", "Swift / rule"]) {
            for (w, f) in &c.first {
                println!("{name}: {w}: {f}");
            }
        }
    }
}
