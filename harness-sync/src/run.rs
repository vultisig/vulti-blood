//! How a differential test runs: its cases over the threads of the machine,
//! each from (seed, number) alone, and what is counted.
//!     VY_SEED=<seed> VY_FIRST=<case> VY_CASES=1 cargo test --offline --profile diff --test <file> <test>
//! VY_PERCENT scales every count (100 by default: the counts of the report).

use crate::{Answer, Rng};
use std::collections::BTreeMap;

pub fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

#[derive(Default)]
pub struct Tally {
    pub case: u64,
    ran: u64,
    compared: u64,
    mismatches: u64,
    pub bad: Vec<String>,
    notes: BTreeMap<String, u64>,
}

impl Tally {
    /// How often something happened: that a test reaches what it means to.
    pub fn count(&mut self, what: &str) {
        self.add(what, 1);
    }

    pub fn add(&mut self, what: &str, n: u64) {
        match self.notes.get_mut(what) {
            Some(c) => *c += n,
            None => {
                self.notes.insert(what.into(), n);
            }
        }
    }

    pub fn counted(&self, what: &str) -> u64 {
        self.notes.get(what).copied().unwrap_or(0)
    }

    pub fn fail(&mut self, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 10 {
            self.bad.push(format!("case {}: {what}: {detail}", self.case));
        }
    }

    /// The same answer on both sides. What is printed of a difference is
    /// codes and lengths, never the bytes.
    pub fn same(&mut self, what: &str, blood: &Answer, rust: &Answer) {
        self.compared += 1;
        if blood != rust {
            let show = |a: &Answer| format!("code {} and {} bytes", a.code, a.body.len());
            let at = blood.body.iter().zip(&rust.body).position(|(b, r)| b != r);
            self.fail(what, format!("blood {} / rust {}, first difference at {at:?}", show(blood), show(rust)));
        }
    }

    /// Something that must hold.
    pub fn must(&mut self, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.fail(what, "does not hold".into());
        }
    }
}

/// Runs `case` for each case number. Each thread has a state of its own, all
/// made the same, and no case leaves anything in it another would see. Fails on any mismatch.
pub fn run<S>(
    name: &str, salt: u64, cases: u64, state: impl Fn(&mut Rng) -> S + Sync, case: impl Fn(&mut S, &mut Rng, &mut Tally) + Sync,
) {
    let base = env("VY_SEED", 0x5659_2d53_594e_0000);
    let seed = base ^ salt;
    let cases = env("VY_CASES", (cases * env("VY_PERCENT", 100)).div_ceil(100));
    let first = env("VY_FIRST", 0);
    let stop = env("VY_STOP", u64::MAX);
    let threads = env("VY_THREADS", 4).min(cases.max(1));
    let next = std::sync::atomic::AtomicU64::new(first);
    let start = std::time::Instant::now();
    let tallies: Vec<Tally> = std::thread::scope(|s| {
        let all: Vec<_> = (0..threads)
            .map(|_| {
                let (state, case, next) = (&state, &case, &next);
                s.spawn(move || {
                    let mut tally = Tally::default();
                    let mut st = state(&mut Rng::for_case(seed ^ 0x7374_6174_65, 0));
                    loop {
                        // VY_STOP: enough mismatches, for a copy that is broken.
                        if tally.mismatches >= stop {
                            return tally;
                        }
                        tally.ran += 1;
                        let i = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                        if i >= first + cases {
                            tally.ran -= 1;
                            return tally;
                        }
                        tally.case = i;
                        case(&mut st, &mut Rng::for_case(seed, i), &mut tally);
                    }
                })
            })
            .collect();
        all.into_iter().map(|h| h.join().unwrap()).collect()
    });
    let mut sum = Tally::default();
    for t in tallies {
        sum.ran += t.ran;
        sum.compared += t.compared;
        sum.mismatches += t.mismatches;
        sum.bad.extend(t.bad);
        for (k, n) in &t.notes {
            sum.add(k, *n);
        }
    }
    let notes: Vec<String> = sum.notes.iter().map(|(w, n)| format!("{w}={n}")).collect();
    println!(
        "{name}: cases={} compared={} mismatches={} seed={base:#x} first={first} seconds={:.1}\n    {}",
        sum.ran,
        sum.compared,
        sum.mismatches,
        start.elapsed().as_secs_f64(),
        notes.join(" ")
    );
    sum.bad.iter().take(12).for_each(|b| println!("  MISMATCH {b}"));
    assert_eq!(sum.mismatches, 0, "{name}: {} mismatches", sum.mismatches);
}
