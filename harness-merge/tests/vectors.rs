//! vectors/merge.jsonl against the reference (directly, and through its C
//! exports) and against the Blood library.

use vb_kit::Tally;
use vb_merge::blood::Blood;
use vb_merge::gen::{cases, from_line, run, Case};
use vb_merge::reference::RustRef;
use vb_merge::seam_c::CSeam;
use vb_merge::Merge;

fn vectors() -> Vec<(Case, Option<Vec<u8>>)> {
    let path = vb_kit::repo_root().join("vectors/merge.jsonl");
    let text = std::fs::read_to_string(path).expect("vectors/merge.jsonl is there");
    let v: Vec<_> = text.lines().map(from_line).collect();
    assert!(v.len() >= 600, "only {} cases", v.len());
    v
}

fn check(name: &str, m: &dyn Merge) {
    let mut t = Tally::new();
    for (i, (c, want)) in vectors().iter().enumerate() {
        t.case(&c.op, i + 1, want.as_deref(), run(m, c).as_deref(), None);
    }
    println!("{name} against the vectors:\n{}", t.report());
    t.assert_clean();
}

#[test]
fn the_reference_reproduces_the_vectors() {
    check("the Rust reference", &RustRef);
    check("the Rust reference through C", &CSeam);
}

#[test]
fn the_file_is_what_the_generator_makes() {
    let file: Vec<Case> = vectors().into_iter().map(|(c, _)| c).collect();
    assert!(file == cases(), "regenerate: cargo run --release -p vb-merge --bin vectors");
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::new();
    for (i, (c, want)) in vectors().iter().enumerate() {
        let got = run(&blood, c);
        t.case(&c.op, i + 1, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!("Blood against the vectors, {} cases:\n{}", t.cases(), t.report());
    t.assert_clean();
}
