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

/// What the hardening changed of the 1165 answers from before it, and that
/// it changed nothing else: an answer is the same bit for bit, or it was a
/// refusal (the Rust panicked there), or it is one of the two results that
/// were wrong on purpose to change: whiten's NaNs, now 0 and every other
/// value the same; a crop past the right edge, which went on into the next
/// row.
#[test]
fn the_answers_from_before_stand() {
    let file = std::fs::read(vectors::path_before()).expect("vectors/picture.before.bin");
    let old = vectors::read(&file).expect("a well-formed vectors file");
    assert_eq!(old.len(), gen::BEFORE);
    let blood = Blood::load_or_skip();
    let sides: Vec<(&str, &dyn Seam)> = std::iter::once(("the reference", &Direct as &dyn Seam))
        .chain(blood.iter().map(|b| ("Blood", b as &dyn Seam)))
        .collect();
    for (who, side) in sides {
        let (mut same, mut refused) = (0, 0);
        let (mut answered, mut nans, mut values) = (0, 0, 0);
        let mut crops = vec![];
        for (i, (case, was)) in old.iter().enumerate() {
            let now = side.run(case);
            let (was, now) = match (was, now.bytes()) {
                (None, None) => {
                    refused += 1;
                    continue;
                }
                (None, Some(_)) => {
                    answered += 1;
                    continue;
                }
                (Some(_), None) => panic!("{who}: case {i} is refused now"),
                (Some(a), Some(b)) => (a, b),
            };
            if was == now {
                same += 1;
            } else if case.name() == "whiten" {
                assert_eq!(was.len(), now.len(), "{who}: case {i}");
                for (a, b) in was.chunks_exact(4).zip(now.chunks_exact(4)) {
                    if f32::from_le_bytes(a.try_into().unwrap()).is_nan() {
                        assert_eq!(b, [0; 4], "{who}: case {i}");
                        values += 1;
                    } else {
                        assert_eq!(a, b, "{who}: case {i}");
                    }
                }
                nans += 1;
            } else {
                assert_eq!(case.name(), "crop", "{who}: case {i} changed");
                let w = u32::from_le_bytes(case.slices[0][..4].try_into().unwrap()) as u64;
                assert!(case.nums[0] + case.nums[2] > w, "{who}: case {i} is inside the image");
                crops.push(i);
            }
        }
        println!(
            "{who}, of {} answers from before: {same} the same, {refused} refused still, \
             {answered} refused then and answered now, {nans} of whiten the same but for \
             {values} NaNs now 0, {} crops past the edge changed ({crops:?})",
            old.len(),
            crops.len()
        );
        assert_eq!(same + refused + answered + nans + crops.len(), old.len());
    }
}
