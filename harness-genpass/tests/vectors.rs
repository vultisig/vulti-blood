//! vectors/genpass.tsv against the reference, its C exports and the
//! Blood library.

use vb_genpass::{gen, vectors, BloodSeam, CSeam, Case, Genpass, RustRef};
use vb_kit::Tally;

fn check(u: &dyn Genpass) {
    let mut t = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        t.case(c.op(), i + 1, want.as_deref(), u.run(c).as_deref(), None);
    }
    t.assert_clean();
}

#[test]
fn rust_reference_reproduces_the_vectors() {
    check(&RustRef);
}

#[test]
fn c_seam_reproduces_the_vectors() {
    check(&CSeam);
}

/// The file is what the generator and the reference write now.
#[test]
fn the_file_is_the_generators() {
    let file = std::fs::read_to_string(vectors::path()).unwrap();
    assert!(file == vectors::write(&gen::cases(), &RustRef), "regenerate vectors/genpass.tsv and review its diff");
}

/// What the cases are there for: every word of the list, every special
/// character, passwords refused and streams that run out.
#[test]
fn the_vectors_cover_the_list() {
    let mut words = std::collections::BTreeSet::new();
    let mut specials = std::collections::BTreeSet::new();
    let (mut made, mut none) = (0, 0);
    for (c, out) in vectors::read() {
        let Case::Generate { .. } = c else { continue };
        let Some(out) = out else {
            none += 1;
            continue;
        };
        made += 1;
        let p = String::from_utf8(out[4..].to_vec()).unwrap();
        let mut word = String::new();
        for ch in p.chars().chain(['.']) {
            if !ch.is_ascii_lowercase() && !word.is_empty() {
                words.insert(std::mem::take(&mut word));
            }
            if ch.is_ascii_alphabetic() {
                word.push(ch.to_ascii_lowercase());
            } else if ch.is_ascii_punctuation() && ch != '.' {
                specials.insert(ch);
            }
        }
    }
    println!("{made} passwords, {none} refused, {} words, {} special characters", words.len(), specials.len());
    assert_eq!((words.len(), specials.len()), (2048, 8));
    assert!(made > 400 && none > 100);
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(b) = BloodSeam::load_or_skip() else { return };
    let mut t = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        let got = b.run(c);
        t.case(c.op(), i + 1, want.as_deref(), got.as_deref(), b.take_trap().as_ref());
    }
    println!("Blood against vectors/genpass.tsv: {} cases, {} mismatches, {} traps\n{}", t.cases(), t.mismatches(), b.lib.traps(), t.report());
    t.assert_clean();
}
