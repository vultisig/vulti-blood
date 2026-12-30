//! `big [entries]`: vaults of 0, 1 and that many (100,000) entries, on the
//! three sides, every sort and filter, searches, sites and folders.
use std::rc::Rc;
use std::time::Instant;
use vb_list_model::compare::{changed, why};
use vb_list_model::model::*;
use vb_list_model::{gen, refs::Ref};
use vb_list_rust::{answer, index, refs};

fn main() {
    refs();
    let most = std::env::args().nth(1).map_or(100_000, |a| a.parse().unwrap());
    let mut differ = 0;
    for n in [0, 1, most] {
        let v = Rc::new(gen::long_vault(n));
        let start = Instant::now();
        let ix = index(&v);
        let built = start.elapsed();
        let mut asks = vec![];
        for sort in NAME..=RETIRED {
            for (query, filter) in [("", ALL), ("", 0), ("", 2), ("site1", ALL), ("example", 0), ("zz", ALL)] {
                let used = v.iter().step_by(v.len() / 9 + 1).map(|e| (e.id.clone(), e.created)).collect();
                asks.push(Ask::View { query: query.into(), sort, filter, factor: Factor::default(), only: None, used });
            }
        }
        for e in v.iter().step_by(v.len() / 9 + 1) {
            asks.push(Ask::Site { host: e.host.clone(), used: vec![(e.id.clone(), 5)] });
        }
        let folder = v.iter().filter_map(|e| e.file.as_ref()).map(|f| f.folder.clone()).find(|f| !f.is_empty()).unwrap_or_default();
        for f in ["", &folder] {
            asks.push(Ask::Files { folder: f.into(), query: "1".into(), extra: vec![], from: folder.clone(), to: "Moved/Here".into(), parent: String::new(), name: "New".into(), same: None });
        }
        let cases: Vec<Case> = asks.into_iter().map(|ask| Case { vault_no: n, vault: v.clone(), ask }).collect();
        let start = Instant::now();
        let mine: Vec<Answer> = cases.iter().map(|c| answer(&ix, &c.ask)).collect();
        println!("{n} entries: built in {built:?}, {} questions in {:?}", cases.len(), start.elapsed());
        for r in [Ref::Kotlin, Ref::Swift] {
            let theirs = r.run(&cases);
            for ((c, m), t) in cases.iter().zip(&mine).zip(&theirs) {
                let mut t = Answer::parse(c.ask.op(), t).unwrap();
                if let (Answer::View(t), Answer::View(m)) = (&mut t, m) {
                    if t.factors.is_none() || matches!(r, Ref::Kotlin) {
                        t.factors = m.factors.clone();
                    }
                }
                let parts = changed(&t, m);
                if !parts.is_empty() {
                    differ += 1;
                    println!("  {}: {parts:?}: {:?}", if matches!(r, Ref::Kotlin) { "Kotlin" } else { "Swift" }, why(c, &t, m));
                }
            }
        }
    }
    println!("{differ} answers differ");
}
