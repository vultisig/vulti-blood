//! The vectors file: the generator makes it again byte for byte, the
//! reference through its C symbols reproduces it, and the Blood library.

use vb_kit::{with_nans_of, Tally};
use vb_picture_gallery::api::{Blood, Case, Direct, Fns, RustC, Seam, OPS};
use vb_picture_gallery::vectors::{self, Answer};
use vb_picture_gallery::gen;

fn load() -> Vec<(Case, Answer)> {
    let file = std::fs::read(vectors::path()).expect("vectors/picture_gallery.bin (bin picture_gallery-vectors writes it)");
    vectors::read(&file).expect("a well-formed vectors file")
}

#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "the file holds the answers of the Mac's libm; the_cases_agree_here")]
fn the_reference_writes_the_same_file() {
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
#[cfg_attr(not(target_os = "macos"), ignore = "the file holds the answers of the Mac's libm; the_cases_agree_here")]
fn the_reference_reproduces_the_vectors_through_c() {
    let c = RustC(Fns::reference());
    let mut t = Tally::new();
    for (i, (case, want)) in load().iter().enumerate() {
        let got = Answer::of(&c.run(case));
        t.case(case.name(), i, want.bytes().as_deref(), got.bytes().as_deref(), None);
    }
    t.assert_clean();
}

#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "the file holds the answers of the Mac's libm; the_cases_agree_here")]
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

/// The gallery's five pictures whose trees moved (issue 6 of
/// blood/picture_gallery/HARDENING.md).
fn moved(case: &Case) -> bool {
    let n = &case.nums;
    match case.name() {
        "gallery" => n[0] % 12 == 8 || n[0] % 48 == 18,
        // Farmland; a lagoon with an island.
        "render" => n[0] == 8 || n[0] == 6 && n[1] % 4 == 1,
        _ => false,
    }
}

/// What the hardening changed of the answers from before it, and that it
/// changed nothing else. An answer is the same bit for bit, or it was a
/// refusal (the Rust panicked there), or it is one of these: a drawn
/// picture, in fewer than one byte in 10,000 (another sine in the last place,
/// another sum; a pixel on an edge may then fall to its other side), except
/// where trees moved; the sweep's functions 1, 17 and 18, which are asked
/// for others now. Pictures of 320 x 240 are kept as digests: how far those
/// moved is in tests/vulti.rs.
#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "the file holds the answers of the Mac's libm; the_cases_agree_here")]
fn the_answers_from_before_stand() {
    let file = std::fs::read(vectors::path_before()).expect("vectors/picture_gallery.before.bin");
    let old = vectors::read(&file).expect("a well-formed vectors file");
    assert_eq!(old.len(), gen::BEFORE);
    let blood = Blood::load_or_skip();
    let sides: Vec<(&str, &dyn Seam)> = std::iter::once(("the reference", &Direct as &dyn Seam))
        .chain(blood.iter().map(|b| ("Blood", b as &dyn Seam)))
        .collect();
    for (who, side) in sides {
        let mut n = std::collections::BTreeMap::<String, usize>::new();
        let mut far = (0, 0, 0u8);
        for (i, (case, was)) in old.iter().enumerate() {
            let now = Answer::of(&side.run(case));
            let what = match (was, &now) {
                (Answer::None, Answer::None) => "refused still".into(),
                (Answer::None, _) => format!("{}: refused then, answered now", case.name()),
                (_, Answer::None) => panic!("{who}: case {i} is refused now"),
                (a, b) if a == b => "the same".into(),
                (Answer::Whole(a), Answer::Whole(b)) if ["gallery", "render"].contains(&case.name()) => {
                    assert_eq!(a.len(), b.len(), "{who}: case {i}");
                    if moved(case) {
                        format!("{}: trees moved", case.name())
                    } else {
                        let d: Vec<u8> = a.iter().zip(b).map(|(a, b)| a.abs_diff(*b)).collect();
                        far = (far.0 + d.iter().filter(|d| **d > 0).count(), far.1 + d.len(), far.2.max(*d.iter().max().unwrap()));
                        format!("{}: a last place", case.name())
                    }
                }
                (Answer::Digest(a, _), Answer::Digest(b, _)) if ["gallery", "render"].contains(&case.name()) => {
                    assert_eq!(a, b, "{who}: case {i}");
                    format!("{}: large, its digest differs", case.name())
                }
                _ => {
                    let asked = case.name() == "math" && [1, 17, 18].contains(&case.nums[0]);
                    assert!(asked, "{who}: case {i}, {}, changed", case.name());
                    "math: another function".into()
                }
            };
            *n.entry(what).or_default() += 1;
        }
        println!(
            "{who}, of {} answers from before: {n:#?}; in the pictures that moved by a last place, \
             {} bytes of {}, by at most {}",
            old.len(), far.0, far.1, far.2
        );
        assert!(far.0 * 10_000 < far.1, "{who}: {} bytes", far.0);
        assert_eq!(n.values().sum::<usize>(), old.len());
    }
}

/// Off the Mac, where libm rounds some answers another way: the file's cases
/// again, with the reference as it is built here to compare with, and how many
/// of the file's answers that reference gives.
#[test]
#[cfg_attr(target_os = "macos", ignore = "the file is this system's own: the other tests")]
fn the_cases_agree_here() {
    let blood = Blood::load_or_skip();
    let c = RustC(Fns::reference());
    let (mut through, mut t) = (Tally::new(), Tally::new());
    let (mut nans, mut others) = (0, 0);
    let v = load();
    for (i, (case, stored)) in v.iter().enumerate() {
        let want = Direct.run(case);
        through.case(case.name(), i, want.bytes(), c.run(case).bytes(), None);
        others += (Answer::of(&want) != *stored) as usize;
        if let Some(b) = &blood {
            let (got, n) = with_nans_of(want.bytes(), b.run(case).bytes());
            nans += n;
            t.case(case.name(), i, want.bytes(), got.as_deref(), b.lib.take_trap().as_ref());
        }
    }
    println!(
        "{others} of the file's {} answers are not this system's reference's, NaNs' bits \
         counted; Blood against that reference, {nans} NaNs of other bits passed over:\n{}",
        v.len(), t.report()
    );
    through.assert_clean();
    t.assert_clean();
}
