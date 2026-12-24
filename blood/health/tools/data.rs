//! Writes ../words.blood and ../casing.blood: the BIP-39 list of vulti-core's
//! genpass.rs, and the parts of Unicode's casing that Blood's std does not
//! have, read off Rust's own `char` methods. Data only.
//!
//!   rustc --edition 2021 -O -o /tmp/health-data data.rs
//!   /tmp/health-data <vulti-core/src/words/bip39-english.txt> <blood/health>

use std::fmt::Write;

fn ranges(f: impl Fn(char) -> bool) -> Vec<(u32, u32)> {
    let mut r: Vec<(u32, u32)> = vec![];
    for c in ('\0'..=char::MAX).filter(|&c| f(c)).map(u32::from) {
        match r.last_mut() {
            Some(x) if x.1 + 1 == c => x.1 = c,
            _ => r.push((c, c)),
        }
    }
    r
}

fn table(out: &mut String, doc: &str, name: &str, r: &[(u32, u32)]) {
    writeln!(out, "\n{doc}\npub const {name}: [(u32, u32); {}] = [", r.len()).unwrap();
    for row in r.chunks(4) {
        let row: Vec<String> = row.iter().map(|(a, b)| format!("({a:#x}, {b:#x}),")).collect();
        writeln!(out, "    {}", row.join(" ")).unwrap();
    }
    out.push_str("]\n");
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let words = std::fs::read_to_string(&args[1]).unwrap();
    let words: Vec<&str> = words.lines().filter(|w| !w.is_empty()).collect();
    let out = format!(
        "// The BIP-39 English list, from vulti-core's words/bip39-english.txt.\n\
         // Written by tools/data.rs. Data only.\nnamespace health.genpass\n\n\
         const WORDS: str = r#\"{}\"#\n",
        words.join("\n")
    );
    std::fs::write(format!("{}/words.blood", args[2]), out).unwrap();

    let mut out = String::from(
        "// Casing that Blood's std does not have, read off Rust's `char` methods\n\
         // (Unicode 18). Written by tools/data.rs. Data only: inclusive ranges.\n\
         namespace health.text\n",
    );
    table(
        &mut out,
        "/// Characters whose uppercase is two or three characters.",
        "LONG_UPPER",
        &ranges(|c| c.to_uppercase().count() > 1),
    );
    table(
        &mut out,
        "/// Uppercase characters that have no lowercase (styled capitals).",
        "ONLY_UPPER",
        &ranges(|c| c.is_uppercase() && c.to_lowercase().eq([c])),
    );
    table(
        &mut out,
        "/// Characters that have a lowercase and are not uppercase (titlecase).",
        "TITLE",
        &ranges(|c| !c.is_uppercase() && !c.to_lowercase().eq([c])),
    );
    std::fs::write(format!("{}/casing.blood", args[2]), out).unwrap();
}
