//! Every Unicode character through the places where its case, or whether it
//! is a letter or whitespace, shows in the answer.

use vb_idscan::{gen, BloodSeam, Idscan, RustRef};
use vb_kit::Tally;

#[test]
fn every_character_is_cased_and_classed_alike() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let all: Vec<char> = ('\0'..=char::MAX).filter(|c| !matches!(c, '\n' | '\r' | '\u{1e}')).collect();
    let mut t = Tally::new();
    let mut run = |c: gen::Case, n: usize| {
        let (want, got) = (RustRef.run(&c), blood.run(&c));
        assert!(!want.is_trap());
        t.case(c.op, n, want.bytes(), got.bytes(), blood.lib.take_trap().as_ref());
    };
    // Names: a word's first letter and its rest, whitespace, and a sigma
    // before and after the character.
    for (n, part) in all.chunks(64).enumerate() {
        let words: String = part.iter().map(|c| format!("{c}a X{c}X A{c}Σ {c}Σ AΣ{c} AΣ{c}A ")).collect();
        run(gen::aamva(&format!("ANSI\nDAQ1\nDCS{words}\nDACA")), n);
    }
    // A line in capitals, and a letter before a misread label.
    for &c in &all {
        run(gen::printed::<_, &str>(&["LICENCE".into(), format!("LICENCE NO 1234{c}5")], &[]), c as usize);
        run(gen::printed::<_, &str>(&["LICENCE".into(), format!("{c}LICENDE NO 1234567")], &[]), c as usize);
    }
    println!("Every character, Blood against the reference:\n{}", t.report());
    t.assert_clean();
}
