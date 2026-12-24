//! `importways N SEED [COMMIT]`: N random exports of each kind (every day's
//! formats, letters whose case is hard, odd addresses), and the kept vectors,
//! through Kotlin, Swift and the core. The apps run with the core's site rule
//! (`VULTI_RUST` on), as the importer in the core does; and once more with it
//! off, which is what a release build of APPS_COMMIT does. With COMMIT, the
//! apps of that commit too, whose importer is the core's behind the old names.

use std::collections::BTreeMap;
use std::sync::Mutex;
use vb_import_rust::{gen, rust, says, App, Apps};
use vb_password_import::blood::Blood;
use vb_password_import::{gen as before, vectors, Answer, Case, Ran};

/// What two answers differ in first, how often, and one example.
#[derive(Default)]
struct Differences(BTreeMap<String, (usize, String)>);

impl Differences {
    fn add(&mut self, who: &str, c: &Case, a: &Ran, b: &Ran) {
        if a == b {
            return;
        }
        let what = match (Answer::read(&a.answer), Answer::read(&b.answer)) {
            (Some(x), Some(y)) if x != y => x.aspect(&y),
            _ => "login page",
        };
        let e = self.0.entry(format!("{who} | {what}")).or_default();
        e.0 += 1;
        let example = format!("{}: {:?}\n    {}\n    {}", c.name, String::from_utf8_lossy(&c.data), says(a), says(b));
        if e.1.is_empty() || example.len() < e.1.len() {
            e.1 = example;
        }
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let n: usize = args.first().map_or(1000, |n| n.parse().unwrap());
    let seed: u64 = args.get(1).map_or(7, |n| n.parse().unwrap());
    let old = Apps::of("apps", include_str!("../../APPS_COMMIT").trim());
    let new = args.get(2).map(|c| Apps::of("new", c));

    let of: [(&str, fn(u64, usize) -> Vec<Case>); 3] =
        [("random", before::randoms), ("casing", before::casings), ("odd", gen::odd)];
    // Parts of 20,000, each with a seed of its own.
    let mut jobs: Vec<(&str, Box<dyn Fn() -> Vec<Case> + Send + Sync>)> = vec![("vectors", Box::new(before::cases))];
    for (name, make) in of {
        for (i, at) in (0..n).step_by(20_000).enumerate() {
            jobs.push((name, Box::new(move || make(seed * 1000 + i as u64, (n - at).min(20_000)))));
        }
    }
    let next = Mutex::new(jobs.iter());
    // Files, refused, rows' new logins, and the differences that must not be.
    let sums: Mutex<BTreeMap<&str, [usize; 6]>> = Mutex::default();
    let (must, sites) = (Mutex::new(Differences::default()), Mutex::new(Differences::default()));
    std::thread::scope(|s| {
        for _ in 0..4 {
            s.spawn(|| loop {
                let Some((name, make)) = next.lock().unwrap().next() else { break };
                let cases = make();
                let core: Vec<Ran> = cases.iter().map(rust).collect();
                let mut sum = [cases.len(), 0, 0, 0, 0, 0];
                for r in &core {
                    match Answer::read(&r.answer) {
                        Some(Answer::Plan { duplicates, repeated, unusable, entries, .. }) => {
                            sum[2] += entries.len();
                            sum[3] += duplicates as usize;
                            sum[4] += repeated as usize;
                            sum[5] += unusable as usize;
                        }
                        _ => sum[1] += 1,
                    }
                }
                let check = |who: &str, d: &Mutex<Differences>, got: Vec<Ran>| {
                    let mut d = d.lock().unwrap();
                    for ((c, a), b) in cases.iter().zip(&core).zip(&got) {
                        d.add(who, c, a, b);
                    }
                };
                check("Kotlin", &must, old.run(App::Kotlin, true, &cases));
                check("Swift", &must, old.run(App::Swift, true, &cases));
                if let Some(new) = &new {
                    check("new Kotlin", &must, new.run(App::Kotlin, true, &cases));
                    check("new Swift", &must, new.run(App::Swift, true, &cases));
                    // Off is what it was.
                    let mut d = must.lock().unwrap();
                    for app in [App::Kotlin, App::Swift] {
                        let (a, b) = (old.run(app, false, &cases), new.run(app, false, &cases));
                        for ((c, a), b) in cases.iter().zip(&a).zip(&b) {
                            d.add(&format!("{app:?} off, old and new"), c, a, b);
                        }
                    }
                }
                check("Kotlin, old site rule", &sites, old.run(App::Kotlin, false, &cases));
                check("Swift, old site rule", &sites, old.run(App::Swift, false, &cases));
                let mut sums = sums.lock().unwrap();
                let all = sums.entry(name).or_default();
                all.iter_mut().zip(sum).for_each(|(a, b)| *a += b);
            });
        }
    });
    println!("| files | | refused | new logins | already there | repeated | empty rows |\n|---|---|---|---|---|---|---|");
    let sums = sums.into_inner().unwrap();
    let mut total = 0;
    for (name, [files, refused, new, dup, rep, empty]) in &sums {
        println!("| {name} | {files} | {refused} | {new} | {dup} | {rep} | {empty} |");
        total += files;
    }
    println!("{total} files\n");
    let show = |d: Differences| {
        for (who, (n, example)) in &d.0 {
            println!("{who} | {n}\n  {example}");
        }
        d.0.values().map(|d| d.0).sum::<usize>()
    };
    println!("With the site rule there was before, the core's answer against (decided by sites.md):");
    show(sites.into_inner().unwrap());

    // The Blood port, with the core it is pinned to and the site rule it is a port of: the vectors.
    println!("\nThe Blood port's vectors: the core against the answers kept there, by what differs:");
    let mut d = Differences::default();
    let mut port = Differences::default();
    let blood = Blood::load();
    let kept = vectors();
    for v in &kept {
        d.add("vectors", &v.case, &rust(&v.case), &v.kotlin);
        if let Some((a, pages)) = blood.as_ref().and_then(|b| b.run(&v.case)) {
            port.add("Blood", &v.case, &v.kotlin, &Ran { answer: a.bytes(), pages });
        }
    }
    println!("{} of {} differ", show(d), kept.len());
    println!("Blood itself against its vectors ({}): {} differ", if blood.is_some() { "run" } else { "not built" }, show(port));

    println!("\nDifferences that must not be:");
    let n = show(must.into_inner().unwrap());
    println!("{n} differences in {total} files");
    std::process::exit((n != 0) as i32);
}
