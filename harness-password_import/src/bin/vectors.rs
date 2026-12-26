//! Writes vectors/password_import.tsv: every case with the reference's answer
//! (lib.rs has the formats, `vectors` reads it back). One line a case, tabs
//! between: name, the case, the answer, the login pages, and of each new login
//! `id:added:changed`. The case and the answer are hex, each page is hex or
//! `-`. The random bytes and the date are those of the case's place
//! (rust.rs, `random_for`, `now_of`).

use vb_password_import::{gen, rust, to_lines, Ran};

fn main() {
    let cases = gen::cases();
    let ran: Vec<Ran> = cases.iter().enumerate().map(|(i, c)| rust::file(c, i)).collect();
    let text = to_lines(&cases, &ran);
    std::fs::write(vb_kit::repo_root().join("vectors/password_import.tsv"), &text).expect("written");
    println!("vectors/password_import.tsv: {} cases, {} bytes; {} refused", cases.len(), text.len(), ran.iter().filter(|r| r.answer[0] != 1).count());
}
