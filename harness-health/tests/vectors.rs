//! vectors/health.jsonl against the reference (directly and through its C
//! symbols) and against the Blood library.

use vb_health::{gen, vectors, CSeam, Health, RustRef};
use vb_kit::Tally;

#[test]
fn the_reference_reproduces_the_vectors() {
    let all = vectors::load();
    let cases = gen::cases();
    assert!(all.len() >= 600, "{} vectors", all.len());
    assert!(
        all.iter().map(|x| &x.0).eq(&cases),
        "the file is what the generator makes"
    );
    let c_seam = CSeam::reference();
    for (i, (c, want)) in all.iter().enumerate() {
        assert!(RustRef.run(c) == *want, "vector {i} ({})", c.op);
        assert!(c_seam.run(c) == *want, "vector {i} ({}), C seam", c.op);
    }
    println!("the reference: {} vectors, all the same", all.len());
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = CSeam::blood() else { return };
    let mut tally = Tally::new();
    for (i, (c, want)) in vectors::load().iter().enumerate() {
        let got = blood.run(c);
        tally.case(
            c.op,
            i,
            want.as_deref(),
            got.as_deref(),
            blood.take_trap().as_ref(),
        );
    }
    println!("Blood against the vectors:\n{}", tally.report());
    tally.assert_clean();
}
