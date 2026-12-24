//! The vectors file: the generator makes it again byte for byte, the
//! reference through its C symbols reproduces it, and the Blood library.

use vb_kit::Tally;
use vb_picture_gallery::api::{Blood, Case, Direct, Fns, RustC, Seam, OPS};
use vb_picture_gallery::vectors::{self, Answer};
use vb_picture_gallery::gen;

fn load() -> Vec<(Case, Answer)> {
    let file = std::fs::read(vectors::path()).expect("vectors/picture_gallery.bin (bin picture_gallery-vectors writes it)");
    vectors::read(&file).expect("a well-formed vectors file")
}

#[test]
fn the_reference_writes_the_same_file() {
    if !vb_picture_gallery::reference_is_optimised() {
        return;
    }
    let file = std::fs::read(vectors::path()).expect("vectors/picture_gallery.bin");
    assert!(vectors::write(&gen::vector_cases(), &Direct) == file, "the file is stale");
}

#[test]
fn every_operation_has_results_and_refusals() {
    let v = load();
    for (i, op) in OPS.iter().enumerate() {
        let some = v.iter().filter(|(c, a)| c.op == i && *a != Answer::None).count();
        let none = v.iter().filter(|(c, a)| c.op == i && *a == Answer::None).count();
        assert!(some > 0, "{op} has no result");
        let any_input = ["info", "style_of", "variant_of", "name_of"].contains(op);
        assert!(none > 0 || any_input, "{op} has no refusal");
    }
}

#[test]
fn the_reference_reproduces_the_vectors_through_c() {
    if !vb_picture_gallery::reference_is_optimised() {
        return;
    }
    let c = RustC(Fns::reference());
    let mut t = Tally::new();
    for (i, (case, want)) in load().iter().enumerate() {
        let got = Answer::of(&c.run(case));
        t.case(case.name(), i, want.bytes().as_deref(), got.bytes().as_deref(), None);
    }
    t.assert_clean();
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut t = Tally::new();
    let v = load();
    for (i, (case, want)) in v.iter().enumerate() {
        let got = Answer::of(&blood.run(case));
        t.case(case.name(), i, want.bytes().as_deref(), got.bytes().as_deref(), blood.lib.take_trap().as_ref());
    }
    println!("Blood against {} vectors:\n{}", v.len(), t.report());
    t.assert_clean();
}
