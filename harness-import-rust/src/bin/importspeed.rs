//! An import of 5,000 everyday logins into a vault of 500, by vulti-core's
//! importer and by the Blood port with the same core behind it: 61 runs of each,
//! in turn. The ids, which only the core's makes, come from a source that costs
//! nothing here. `cargo run --release -p vb-import-rust --bin importspeed`.
//! `importspeed check N SEED`: a fingerprint of all the port answers to the kept
//! cases and N random files of each kind, to hold two builds of it against each
//! other, and how many answers are not the core's: the port has the site rules of
//! the apps before the core's importer (reports/alignment/import.md).

use rand_core::{Infallible, TryCryptoRng, TryRng};
use std::hash::{Hash, Hasher};
use std::hint::black_box;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, Answer, Case};
use vulti_core::vault::Entry;
use zeroize::Zeroizing;

/// Not random: for the clock alone.
struct Count(u64);
impl TryRng for Count {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        Ok(self.try_next_u64()? as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        Ok(self.0)
    }
    fn try_fill_bytes(&mut self, b: &mut [u8]) -> Result<(), Infallible> {
        for c in b.chunks_mut(8) {
            c.copy_from_slice(&self.try_next_u64()?.to_le_bytes()[..c.len()]);
        }
        Ok(())
    }
}
impl TryCryptoRng for Count {}

fn check(n: usize, seed: u64) {
    let blood = Blood::load().expect("scripts/build-blood.sh password_import");
    for (name, cases) in [("kept", gen::cases()), ("random", gen::randoms(seed, n)), ("casing", gen::casings(seed, n)), ("odd", vb_import_rust::gen::odd(seed, n))] {
        let (mut new, mut refused, mut other) = (0, 0, 0);
        let mut all = std::hash::DefaultHasher::new();
        for c in &cases {
            let want = vb_import_rust::rust(c);
            let (answer, pages) = blood.run(c).expect("no trap");
            match &answer {
                Answer::Plan { entries, .. } => new += entries.len(),
                _ => refused += 1,
            }
            let answer = answer.bytes();
            (&answer, &pages).hash(&mut all);
            other += (answer != want.answer || pages != want.pages) as u32;
        }
        println!("{name}: {} files, {refused} refused, {new} new logins, fingerprint {:016x}; {other} not as the core", cases.len(), all.finish());
    }
    assert_eq!(blood.lib.traps(), 0);
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a.first().is_some_and(|a| a == "check") {
        return check(a[1].parse().unwrap(), a[2].parse().unwrap());
    }
    let data = gen::everyday(5000);
    let existing: Vec<_> = (0..500).map(|i| gen::login(&format!("old{i}.example"), &format!("user{i}"), &format!("pw{i}"))).collect();
    let c = Case { name: "everyday".into(), data, existing, later: vec![] };
    let blood = Blood::load().expect("scripts/build-blood.sh password_import");
    let want = vb_import_rust::rust(&c);
    let Some(Answer::Plan { entries, .. }) = Answer::read(&want.answer) else { panic!("a plan") };
    let (answer, pages) = blood.run(&c).unwrap();
    assert!(answer.bytes() == want.answer && pages == want.pages, "the answers differ");
    println!("{} logins, {} bytes; milliseconds, median (fastest) of 61\n", entries.len(), c.data.len());
    println!("| | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|");
    let there: Vec<Entry> = (c.existing.iter())
        .map(|l| Entry { host: l.host.clone(), username: l.username.clone(), password: l.password.clone(), notes: l.notes.clone(), ..Entry::default() })
        .collect();
    let framed = vault(&c.existing);
    let mut t = [vec![], vec![]];
    for i in 0..66 {
        let copy = Zeroizing::new(c.data.clone());
        let began = std::time::Instant::now();
        black_box(vulti_core::password_import::plan_file(copy, &there, 1000, &mut Count(i)).ok().unwrap());
        let rust = began.elapsed();
        let began = std::time::Instant::now();
        black_box(blood.import(&c.data, &framed).unwrap().ok().unwrap());
        if i >= 5 {
            t[0].push(rust.as_secs_f64() * 1e3);
            t[1].push(began.elapsed().as_secs_f64() * 1e3);
        }
    }
    t.iter_mut().for_each(|v| v.sort_by(f64::total_cmp));
    let [(rm, rf), (bm, bf)] = [0, 1].map(|i| (t[i][30], t[i][0]));
    println!("| the whole import | {rm:.2} ({rf:.2}) | {bm:.2} ({bf:.2}) | {:.2} ({:.2}) |", bm / rm, bf / rf);
    // Blood's own three calls, without what is asked of the core and the frames of the caller.
    let read = blood.read(&c.data).unwrap();
    let calls: [(&str, &dyn Fn() -> Vec<u8>); 2] = [("read", &|| blood.read(&c.data).unwrap()), ("ask", &|| blood.ask(&read[1..]).unwrap())];
    for (what, f) in calls {
        let t = vb_kit::time(5, 61, || {
            black_box(f());
        });
        println!("| of it, Blood's `{what}` | | {:.2} ({:.2}) | |", t.median_ns as f64 / 1e6, t.fastest_ns as f64 / 1e6);
    }
    assert_eq!(blood.lib.traps(), 0);
}
