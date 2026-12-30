//! The golden answers, against the reference and against the Blood library.

use vb_csv::{blood::Blood, seam_c::CSeam, vectors, Csv, Direct, OPS};
use vb_kit::Tally;

fn against(imp: &dyn Csv) {
    let mut t = Tally::new();
    for (i, (_, input, want)) in vectors::read().iter().enumerate() {
        for (op, name) in OPS.iter().enumerate() {
            let (got, trap) = imp.call(op, input);
            t.case(name, i, want[op].as_deref(), got.as_deref(), trap.as_ref());
        }
    }
    println!("vectors, {}:\n{}", imp.name(), t.report());
    assert!(t.cases() >= 1000);
    t.assert_clean();
}

#[test]
fn the_file_is_what_the_reference_writes() {
    assert!(std::fs::read_to_string(vectors::path()).unwrap() == vectors::text());
}

/// Each document of [`vectors::checked`] is taken or refused as it says.
#[test]
fn serde_takes_what_the_cases_say() {
    for (doc, ok) in vectors::checked() {
        assert_eq!(
            vb_csv::read_entries(&vb_csv::frame(&[&doc])).is_some(),
            ok,
            "{doc:.300}"
        );
    }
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
