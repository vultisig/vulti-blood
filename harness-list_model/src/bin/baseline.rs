//! Times a list of 5,000 entries on the three sides: Blood through the C
//! seam in this process (reading the vault's frame every time, as an app
//! calling it would), the apps' Kotlin and Swift inside their runners, on
//! entries they already hold. `baseline [runs]`, at least 30.
use std::rc::Rc;
use vb_kit::{fmt_ms, time, Timing};
use vb_list_model::model::*;
use vb_list_model::{gen, refs::{Ref, REFS}, rule, Blood};

fn main() {
    if vb_kit::debug_build() {
        println!("a debug build: these numbers mean nothing");
    }
    let runs = std::env::args().nth(1).map_or(40, |a| a.parse::<usize>().unwrap()).max(30);
    let blood = Blood::load().expect("scripts/build-blood.sh list_model");
    let mixed = Rc::new(gen::long_vault(5000));
    // Logins only: no item, so Kotlin and Swift never call the core for one.
    let logins: Rc<Vec<Entry>> = Rc::new(gen::long_vault(8400).into_iter().filter(|e| e.file.is_none() && e.item.is_none()).take(5000).collect());
    let empty = Rc::new(vec![]);
    let ask = |query: &str, sort| Ask::View { query: query.into(), sort, filter: ALL, factor: Factor::default(), only: None, used: vec![] };
    let mut list: Vec<(String, Case)> = vec![];
    for (no, (name, v)) in [("mixed", &mixed), ("logins", &logins)].into_iter().enumerate() {
        assert_eq!(v.len(), 5000);
        for (what, a) in [
            ("search \"site\" + Name", ask("site", NAME)),
            ("search \"zz\" (few) + Name", ask("zz", NAME)),
            ("Name, sections", ask("", NAME)),
            ("Newest", ask("", NEWEST)),
            ("Label", ask("", LABEL)),
            ("Username", ask("", USERNAME)),
        ] {
            list.push((format!("{name}: {what}"), Case { vault_no: no, vault: v.clone(), ask: a }));
        }
    }
    // What the seam itself costs: the frame read and every key made, no more.
    let read = Case { vault_no: 0, vault: mixed.clone(), ask: Ask::Text { title: "a".into(), file: "b".into(), size: 1, point: ".".into() } };
    let cases: Vec<Case> = list.iter().map(|c| c.1.clone()).collect();
    let rows = |c: &Case| match rule::answer(c) {
        Answer::View(v) => v.visible.len(),
        _ => 0,
    };
    let refs: Vec<Option<Vec<Timing>>> = REFS.iter().map(|r: &Ref| Some(r.time(&cases, 40, runs))).collect();
    println!("5,000 entries, {runs} runs after 40 of warm-up; median (fastest), ms");
    println!("{:<34} {:>6} {:>18} {:>18} {:>18}", "", "rows", "Kotlin", "Swift", "Blood");
    let show = |t: Timing| format!("{} ({})", fmt_ms(t.median_ns), fmt_ms(t.fastest_ns));
    let blood_time = |c: &Case| {
        let (v, a) = (seam_vault(&c.vault), c.ask.frame());
        time(40, runs, || assert!(blood.raw(c.ask.op(), &v, &a).bytes().is_some()))
    };
    for (i, (name, c)) in list.iter().enumerate() {
        let cell = |r: usize| refs.get(r).and_then(Option::as_ref).map_or("not built".into(), |t| show(t[i]));
        println!("{name:<34} {:>6} {:>18} {:>18} {:>18}", rows(c), cell(0), cell(1), show(blood_time(c)));
    }
    println!("{:<34} {:>6} {:>18} {:>18} {:>18}", "mixed: only reading the vault", "", "-", "-", show(blood_time(&read)));
    let none = Case { vault: empty, ..read };
    println!("{:<34} {:>6} {:>18} {:>18} {:>18}", "an empty vault, one title", "", "-", "-", show(blood_time(&none)));
    assert_eq!(blood.lib.traps(), 0);
}
