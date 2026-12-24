//! The vectors file: the generator makes it again byte for byte, the
//! reference through its C symbols reproduces it, and the Blood library.

use vb_kit::Tally;
use vb_picture::api::{Blood, Case, Direct, Fns, RustC, Seam, OPS};
use vb_picture::compare::Drift;
use vb_picture::{gen, vectors};

fn load() -> Vec<(Case, Option<Vec<u8>>)> {
    let file = std::fs::read(vectors::path()).expect("vectors/picture.bin (bin picture-vectors writes it)");
    vectors::read(&file).expect("a well-formed vectors file")
}

#[test]
fn the_reference_writes_the_same_file() {
    let file = std::fs::read(vectors::path()).expect("vectors/picture.bin");
    assert!(vectors::write(&gen::vector_cases(), &Direct) == file, "the file is stale");
}

#[test]
fn every_operation_has_results_and_refusals() {
    let v = load();
    for (i, op) in OPS.iter().enumerate() {
        let some = v.iter().filter(|(c, w)| c.op == i && w.is_some()).count();
        let none = v.iter().filter(|(c, w)| c.op == i && w.is_none()).count();
        assert!(some > 0, "{op} has no result");
        assert!(none > 0 || *op == "conv_encode", "{op} has no refusal");
    }
}

#[test]
fn the_reference_reproduces_the_vectors_through_c() {
    let c = RustC(Fns::reference());
    let mut t = Tally::new();
    for (i, (case, want)) in load().iter().enumerate() {
        t.case(case.name(), i, want.as_deref(), c.run(case).bytes(), None);
    }
    t.assert_clean();
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let (mut t, mut d) = (Tally::new(), Drift::default());
    let v = load();
    for (i, (case, want)) in v.iter().enumerate() {
        let got = blood.run(case);
        d.add(case.name(), want.as_deref(), got.bytes());
        t.case(case.name(), i, want.as_deref(), got.bytes(), blood.lib.take_trap().as_ref());
    }
    println!("Blood against {} vectors:\n{}{}", v.len(), t.report(), d.report());
    t.assert_clean();
}
