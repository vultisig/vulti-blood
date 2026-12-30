//! Times questions about 5,000 entries: the core on the index it holds and with
//! making that first, and Blood through the C seam, which reads the list's
//! frame every time. `baseline [runs]`, at least 30.
use vb_kit::{fmt_ms, time};
use vb_list_model::core::{List, Words, Q};
use vb_list_model::{gen, Blood};

fn main() {
    if vb_kit::debug_build() {
        println!("a debug build: these numbers mean nothing");
    }
    let runs = std::env::args().nth(1).map_or(40, |a| a.parse::<usize>().unwrap()).max(30);
    let blood = Blood::load();
    let v = gen::long_vault(5000);
    let l = List::of(&v, &Words::new());
    let view = |query: &str, sort| Q::View { query: query.into(), sort, kind: 8, factor: None, pill: 1, used: vec![], only: None };
    println!("5,000 entries, {runs} runs after 40 of warm-up; median, ms\n{:<24} {:>12} {:>16} {:>12}", "", "Rust, held", "Rust, made", "Blood");
    for (name, q) in [("Name, no search", view("", 0)), ("\"site\"", view("site", 0)), ("Newest", view("", 1)), ("Label", view("", 3)), ("Username", view("", 4)), ("folders", Q::Folders { extra: vec![] })] {
        let args = q.args(&v);
        assert!(blood.ask(q.op(), &l.frame, &args).bytes() == Some(&q.answer(&l)[..]));
        let held = time(40, runs, || drop(std::hint::black_box(q.answer(&l))));
        let made = time(5, 30, || drop(std::hint::black_box(q.answer(&List::of(&v, &Words::new())))));
        let port = time(40, runs, || drop(std::hint::black_box(blood.ask(q.op(), &l.frame, &args))));
        println!("{name:<24} {:>12} {:>16} {:>12}", fmt_ms(held.median_ns), fmt_ms(made.median_ns), fmt_ms(port.median_ns));
    }
    assert_eq!(blood.lib.traps(), 0);
}
