//! vectors/idscan.jsonl against the reference (directly and through its C
//! symbols) and the Blood library.

use vb_idscan::{vectors, BloodSeam, CSeam, Idscan, RustRef};
use vb_kit::Tally;

fn tally(u: &dyn Idscan) -> Tally {
    let mut t = Tally::new();
    let cases = vectors::read();
    assert!(cases.len() >= 400, "only {} cases", cases.len());
    for (i, (c, want)) in cases.iter().enumerate() {
        let got = u.run(c);
        assert!(!got.is_trap(), "case {} ({}) trapped or panicked", i + 1, c.op);
        t.case(c.op, i + 1, want.as_deref(), got.bytes(), None);
    }
    t
}

#[test]
fn the_reference_reproduces_the_vectors() {
    tally(&RustRef).assert_clean();
    tally(&CSeam).assert_clean();
}

/// The file is what the generator and the reference make now.
#[test]
fn the_file_is_the_generators() {
    let file = std::fs::read_to_string(vectors::path()).unwrap();
    assert!(file == vectors::made().0, "regenerate: cargo run --release -p vb-idscan --bin vectors");
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let t = tally(&blood);
    println!("Blood library against vectors/idscan.jsonl:\n{}", t.report());
    t.assert_clean();
    assert_eq!(blood.lib.traps(), 0);
}
