//! The golden answers, against the reference and against the Blood library.

use vb_csv::{blood::Blood, seam_c::CSeam, vectors, Csv, Direct};
use vb_kit::Tally;

fn against(imp: &dyn Csv) {
    let mut t = Tally::new();
    for (i, (_, input, want)) in vectors::read().iter().enumerate() {
        let (got, trap) = imp.logins_csv(input);
        t.case("logins_csv", i, want.as_deref(), got.as_deref(), trap.as_ref());
    }
    println!("vectors, {}:\n{}", imp.name(), t.report());
    assert!(t.cases() >= 500);
    t.assert_clean();
}

#[test]
fn the_file_is_what_the_reference_writes() {
    assert!(std::fs::read_to_string(vectors::path()).unwrap() == vectors::text());
}

#[test]
fn reference_reproduces_the_vectors() {
    against(&Direct);
    against(&CSeam);
}

#[test]
fn blood_reproduces_the_vectors() {
    if let Some(b) = Blood::load() {
        against(&b);
    }
}
