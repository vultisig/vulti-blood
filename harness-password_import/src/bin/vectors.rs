//! Writes vectors/password_import.tsv: every case with the answer of each
//! reference (lib.rs has the formats, `vectors` reads it back). One line a
//! case, tabs between: name, the case, Kotlin's answer, the documented
//! Kotlin's, Swift's, Swift's login pages. All but the name are hex; `=`
//! is "the same as Kotlin's".

use vb_password_import::{gen, to_lines, Reference};

fn main() {
    let cases = gen::cases();
    let [k, d, s] = [Reference::Kotlin, Reference::Documented, Reference::Swift].map(|r| r.run(&cases));
    let text = to_lines(&cases, &k, &d, &s);
    std::fs::write(vb_kit::repo_root().join("vectors/password_import.tsv"), &text).expect("written");
    let differ = |a: &[vb_password_import::Ran]| a.iter().zip(&k).filter(|(a, k)| a.answer != k.answer).count();
    println!(
        "vectors/password_import.tsv: {} cases, {} bytes; {} refused; Swift differs from Kotlin on {}, the documented Kotlin on {}",
        cases.len(), text.len(), k.iter().filter(|r| r.answer[0] != 1).count(), differ(&s), differ(&d)
    );
}
