//! `threeway [vaults] [seed] [entries]`: the core against both apps, four
//! questions a vault. Counts who agrees, why the rest differ, and where the
//! apps agree and the core does not. `VB_SHOW=<reason>` prints cases.
use std::collections::BTreeMap;
use std::time::Instant;
use vb_list_model::compare::{self, Counts};
use vb_list_model::model::*;
use vb_list_model::refs::Ref;
use vb_list_rust::{answer, index, nasty, refs};

fn decided(x: &Case) -> bool {
    let odd = |s: &str| {
        let t = new_core::sites::trim(s);
        !t.is_empty() && !s.starts_with(t)
    };
    // A capital whose small letter neither system knows yet (`letters`).
    let new = |s: &str| s.chars().any(|c| matches!(c as u32, 0xA7DD | 0xA7E2 | 0xAB6C | 0xAB6D | 0x1DF40..=0x1DF7E));
    match &x.ask {
        Ask::Text { title, .. } => odd(title) || new(title),
        Ask::Files { extra, .. } => extra.iter().any(|f| f.starts_with('/')) || x.vault.iter().any(|e| e.file.as_ref().is_some_and(|f| f.folder.starts_with('/')) || e.item.as_ref().is_some_and(|i| i.folder.starts_with('/'))),
        _ => x.vault.iter().any(|e| {
            [Some(&e.host), Some(&e.username), e.file.as_ref().map(|f| &f.label), e.item.as_ref().map(|i| &i.title)].into_iter().flatten().any(|s| odd(s) || new(s))
        }),
    }
}

fn main() {
    refs();
    let a: Vec<u64> = std::env::args().skip(1).map(|a| a.parse().unwrap()).collect();
    let n = |i: usize, d: u64| a.get(i).copied().unwrap_or(d);
    let (vaults, seed, most) = (n(0, 50_000) as usize, n(1, 7), n(2, 24));
    let show = std::env::var("VB_SHOW").unwrap_or_default();
    let mut left = std::env::var("VB_SHOWN").map_or(5, |s| s.parse().unwrap());
    let mut open = 0;
    let start = Instant::now();
    let mut c = [0usize; 6];
    let mut t = [Counts::default(), Counts::default(), Counts::default()];
    let mut agree: BTreeMap<String, (usize, String)> = BTreeMap::new();
    let mut done = 0;
    while done < vaults {
        let batch = (vaults - done).min(2000);
        let cases = nasty::cases(seed ^ (done as u64) << 32, batch, 4, |r, _| r.below(most + 1) as usize);
        done += batch;
        let (k, s) = std::thread::scope(|x| {
            let run = |r: Ref| {
                let f: Vec<(usize, Vec<Entry>, Ask)> = cases.iter().map(|c| (c.vault_no, if c.vault_no < usize::MAX { (*c.vault).clone() } else { vec![] }, c.ask.clone())).collect();
                move || {
                    let mut last: Option<(usize, std::rc::Rc<Vec<Entry>>)> = None;
                    let cases: Vec<Case> = f
                        .into_iter()
                        .map(|(no, v, ask)| {
                            let vault = match &last {
                                Some((n, v)) if *n == no => v.clone(),
                                _ => std::rc::Rc::new(v),
                            };
                            last = Some((no, vault.clone()));
                            Case { vault_no: no, vault, ask }
                        })
                        .collect();
                    r.run(&cases)
                }
            };
            let (k, s) = (x.spawn(run(Ref::Kotlin)), x.spawn(run(Ref::Swift)));
            (k.join().unwrap(), s.join().unwrap())
        });
        let mut ix = None;
        for (i, x) in cases.iter().enumerate() {
            if ix.as_ref().is_none_or(|(no, _)| *no != x.vault_no) {
                ix = Some((x.vault_no, index(&x.vault)));
            }
            if matches!(x.ask, Ask::Used { .. }) {
                continue;
            }
            let r = answer(&ix.as_ref().unwrap().1, &x.ask);
            let p = |b: &[u8]| Answer::parse(x.ask.op(), b).expect("a runner's answer");
            let (mut k, s) = (p(&k[i]), p(&s[i]));
            let by_kind = matches!(&x.ask, Ask::View { factor, .. } if factor.0 != 0);
            if by_kind {
                // 2FA by kind is only on Apple's.
                k = s.clone();
                c[5] += 1;
            }
            if let (Answer::View(k), Answer::View(s), Answer::View(r)) = (&mut k, &s, &r) {
                // Kotlin has no such list: it is taken to have the core's.
                k.factors = r.factors.clone();
                if s.factors != r.factors && show == "factors" && left > 0 {
                    left -= 1;
                    println!("2FA by kind: Swift {:?}\n              core {:?}", s.factors, r.factors);
                }
            }
            let not = compare::overruled(&k, &s, &r);
            let same = |a: &Answer, b: &Answer| compare::changed(a, b).is_empty();
            if !by_kind {
                c[if !not.is_empty() { 4 } else {
                    match (same(&k, &r), same(&s, &r)) {
                        (true, true) => 0,
                        (true, _) => 1,
                        (_, true) => 2,
                        _ => 3,
                    }
                }] += 1;
                let mut ks = k.clone();
                if let (Answer::View(k), Answer::View(s)) = (&mut ks, &s) {
                    k.factors = s.factors.clone();
                }
                t[0].add("all", x, &ks, &s);
                t[1].add("all", x, &k, &r);
            }
            t[2].add("all", x, &s, &r);
            // Both apps alike and the core not: only for a title that starts
            // with an invisible space, a letter newer than the systems'
            // tables, or two folders of one name (a path starting with "/",
            // which no app saves), which the apps left to a set's own order.
            if !by_kind && !not.is_empty() && !decided(x) {
                open += 1;
                println!("NOT DECIDED {not:?}\n{}", compare::detail(x, &k, &r));
            }
            for w in &not {
                let mut why = compare::why(x, &k, &r).into_iter().collect::<Vec<_>>();
                why.extend(compare::why(x, &s, &r));
                why.sort();
                why.dedup();
                let e = agree.entry(format!("{}{w}: {why:?}", if by_kind { "[2FA by kind] " } else { "" })).or_default();
                e.0 += 1;
                if e.1.is_empty() {
                    e.1 = compare::detail(x, &k, &r);
                }
            }
            if !show.is_empty() && left > 0 {
                for (n, a, b) in [("K/S", &k, &s), ("K/c", &k, &r), ("S/c", &s, &r)] {
                    if compare::why(x, a, b).iter().any(|w| show == format!("{n} {w}")) {
                        left -= 1;
                        println!("{}", compare::detail(x, a, b));
                    }
                }
            }
        }
        eprintln!("{done} vaults, {:?}, {c:?}", start.elapsed());
    }
    println!("{vaults} vaults of 0 to {most}, seed {seed}: all three alike {}, core as Kotlin {}, as Swift {}, as neither {}; THE APPS AGREE AND THE CORE DIFFERS {}; 2FA by kind (Apple only) {}", c[0], c[1], c[2], c[3], c[4], c[5]);
    println!("of those, not decided: {open}");
    for (w, (n, d)) in &agree {
        println!("  {n}: {w}\n{}", d.chars().take(1500).collect::<String>());
    }
    for (c, name) in t.iter().zip(["Kotlin / Swift", "Kotlin / core", "Swift / core"]) {
        println!("{}", c.report(name));
    }
}
