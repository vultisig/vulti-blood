//! `apps [N] [SEED]`: on what the two apps' own importers at APPS_COMMIT, whose
//! place the core's took, part from the core's: the vectors' cases and N random
//! files of each kind, counted by what differs first, with one input each. The
//! runners are built on first use (build-runners.sh; kotlinc, Java 17, and on
//! a Mac swiftc). Nothing here fails: the difference is the decided site rule.

use std::collections::BTreeMap;
use vb_password_import::{gen, rust, Answer, Reference};

fn main() {
    let arg = |i, or: u64| std::env::args().nth(i).map_or(or, |a| a.parse().unwrap());
    let (n, seed) = (arg(1, 5000) as usize, arg(2, 1));
    for (what, cases) in [("kept", gen::cases()), ("random", gen::randoms(seed, n)), ("casing", gen::casings(seed, n)), ("hosts", gen::hosts(seed, n))] {
        for app in [Reference::Kotlin, Reference::Swift] {
            if !app.built() {
                println!("{what}: {app:?} NOT COMPARED, its runner is not built");
                continue;
            }
            let ran = app.run(&cases);
            let mut by: BTreeMap<&str, (usize, &str)> = BTreeMap::new();
            for (i, c) in cases.iter().enumerate() {
                let want = rust::file(c, i);
                let (a, b) = (Answer::read(&want.answer).unwrap(), Answer::read(&ran[i].answer).unwrap());
                if a != b || want.pages != ran[i].pages {
                    let what = if a != b { a.aspect(&b) } else { "login page" };
                    by.entry(what).or_insert((0, &c.name)).0 += 1;
                }
            }
            println!("{what}: {app:?} parts from the core on {} of {}: {by:?}", by.values().map(|x| x.0).sum::<usize>(), cases.len());
        }
    }
}
